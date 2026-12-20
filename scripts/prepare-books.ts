/**
 * Prepare per-chapter audiobook folders for `npm run import`.
 *
 * Source folders hold one MP3 per chapter and a cover, with no Audible
 * metadata. The importer needs the Libation layout: a `Title [ASIN]` folder
 * holding a single audio file, a cover, and a `*.metadata.json`.
 *
 * For each book this:
 *   1. concatenates the chapter MP3s into one file (stream copy, no re-encode —
 *      every input is mp3/44100/mono/64k, so the streams are compatible)
 *   2. embeds chapter marks at the file boundaries, titled from each input's
 *      `title` tag, so `ffprobe -show_chapters` (the importer's first-choice
 *      chapter source) reads them back
 *   3. writes a metadata.json with the fields the importer reads
 *
 * Usage:
 *   npx tsx scripts/prepare-books.ts [--src DIR] [--out DIR] [--dry-run] [--force]
 */

import 'dotenv/config';
import { execFile } from 'child_process';
import fs from 'fs/promises';
import os from 'os';
import path from 'path';
import { promisify } from 'util';

const execFileAsync = promisify(execFile);

const DEFAULT_SRC = path.join(os.homedir(), 'projects/new-books');
const DEFAULT_OUT = path.join(process.cwd(), 'test-data');

/** Tracks excluded from the merged book, matched against the `title` tag. */
const EXCLUDE_TITLE_PATTERNS = [/^Red X Wolf\b/i];

interface BookSpec {
  /** Source folder name under the src directory. */
  folder: string;
  asin: string;
  title: string;
  /** Position in the series. Null imports the book series-attached but unordered. */
  sequence: number | null;
}

/** Matches the existing series rows in production. */
const SERIES = { title: 'The Completionist Chronicles', asin: 'B07FLTRQMM' };

const AUTHOR = { name: 'Dakota Krout', asin: 'B01M2UQD35' };

/** Every other book in the series is narrated by Luke Daniels. */
const NARRATOR = { name: 'Luke Daniels' };

/** The ladder the sibling books in this series carry. */
const CATEGORY_LADDERS = [
  {
    root: 'Genres',
    ladder: [
      { id: '18580606011', name: 'Science Fiction & Fantasy' },
      { id: '18580607011', name: 'Fantasy' },
      { id: '18580615011', name: 'Epic' },
    ],
  },
  {
    root: 'Genres',
    ladder: [
      { id: '18580606011', name: 'Science Fiction & Fantasy' },
      { id: '18580607011', name: 'Fantasy' },
      { id: '18580608011', name: 'Action & Adventure' },
    ],
  },
];

const BOOKS: BookSpec[] = [
  { folder: 'Tenacity__Dakota_Krout', asin: 'B0CK4ZRWMY', title: 'Tenacity', sequence: 9 },
  { folder: 'Thesaurize__Dakota_Krout', asin: 'B0CMR1XPQY', title: 'Thesaurize', sequence: 10 },
  {
    folder: 'Thunderplump__Dakota_Krout',
    asin: 'B0CPFXSNQL',
    title: 'Thunderplump',
    sequence: 11,
  },
  { folder: 'Untapped__Dakota_Krout', asin: 'B0FHK88KH1', title: 'Untapped', sequence: 12 },
];

interface Track {
  filePath: string;
  /** Chapter title, from the file's `title` tag. */
  title: string;
  durationSeconds: number;
}

async function ffprobeFormat(filePath: string): Promise<{ duration: number; title: string }> {
  const { stdout } = await execFileAsync(
    'ffprobe',
    ['-v', 'quiet', '-print_format', 'json', '-show_format', filePath],
    { maxBuffer: 10 * 1024 * 1024 }
  );
  const data = JSON.parse(stdout) as {
    format?: { duration?: string; tags?: Record<string, string> };
  };
  const duration = parseFloat(data.format?.duration ?? '');
  if (!Number.isFinite(duration)) {
    throw new Error(`Could not read duration from ${path.basename(filePath)}`);
  }
  // Fall back to the filename stem when the tag is missing.
  const title = data.format?.tags?.title?.trim() || path.parse(filePath).name;
  return { duration, title };
}

/** Verify every input shares a codec profile, so `-c copy` is safe. */
async function assertUniformStreams(filePaths: string[]): Promise<void> {
  const profiles = new Set<string>();
  for (const filePath of filePaths) {
    const { stdout } = await execFileAsync('ffprobe', [
      '-v',
      'quiet',
      '-select_streams',
      'a:0',
      '-show_entries',
      'stream=codec_name,sample_rate,channels',
      '-of',
      'csv=p=0',
      filePath,
    ]);
    profiles.add(stdout.trim());
  }
  if (profiles.size > 1) {
    throw new Error(
      `Inputs have mismatched audio profiles (${[...profiles].join(' | ')}); ` +
        `stream-copy concat would corrupt the output. Re-encode instead.`
    );
  }
}

async function collectTracks(bookDir: string): Promise<{ tracks: Track[]; excluded: string[] }> {
  const entries = await fs.readdir(bookDir);
  // Names are zero-padded (`001 …`), so a plain sort is the play order.
  const mp3s = entries
    .filter((f) => f.toLowerCase().endsWith('.mp3'))
    .sort((a, b) => a.localeCompare(b, 'en'));

  if (mp3s.length === 0) {
    throw new Error(`No MP3s in ${bookDir}`);
  }

  await assertUniformStreams(mp3s.map((f) => path.join(bookDir, f)));

  const tracks: Track[] = [];
  const excluded: string[] = [];

  for (const name of mp3s) {
    const filePath = path.join(bookDir, name);
    const { duration, title } = await ffprobeFormat(filePath);

    if (EXCLUDE_TITLE_PATTERNS.some((re) => re.test(title))) {
      excluded.push(title);
      continue;
    }

    tracks.push({ filePath, title, durationSeconds: duration });
  }

  return { tracks, excluded };
}

/** ffconcat demuxer list. Single quotes in paths are escaped per ffmpeg's rules. */
function buildConcatList(tracks: Track[]): string {
  return tracks.map((t) => `file '${t.filePath.replace(/'/g, "'\\''")}'`).join('\n') + '\n';
}

/** FFMETADATA1 chapter block: one chapter per input file, at its boundary. */
function buildChapterMetadata(tracks: Track[]): string {
  const lines = [';FFMETADATA1'];
  let cursorMs = 0;

  for (const track of tracks) {
    const startMs = Math.round(cursorMs);
    const endMs = Math.round(cursorMs + track.durationSeconds * 1000);
    lines.push(
      '[CHAPTER]',
      'TIMEBASE=1/1000',
      `START=${startMs}`,
      // ffmpeg treats END as inclusive; back off 1ms so chapters don't overlap.
      `END=${Math.max(startMs, endMs - 1)}`,
      // `=`, `;`, `#`, `\` and newlines are metadata syntax and must be escaped.
      `title=${track.title.replace(/([=;#\\\n])/g, '\\$1')}`
    );
    cursorMs = endMs;
  }

  return lines.join('\n') + '\n';
}

/** Subtitle the sibling books carry, e.g. "The Completionist Chronicles, Book 8". */
function subtitleFor(spec: BookSpec): string | undefined {
  return spec.sequence === null ? undefined : `${SERIES.title}, Book ${spec.sequence}`;
}

function buildMetadataJson(spec: BookSpec, tracks: Track[], totalSeconds: number) {
  const subtitle = subtitleFor(spec);
  return {
    asin: spec.asin,
    title: spec.title,
    ...(subtitle ? { subtitle } : {}),
    authors: [AUTHOR],
    narrators: [NARRATOR],
    series: [
      {
        title: SERIES.title,
        asin: SERIES.asin,
        ...(spec.sequence !== null ? { sequence: String(spec.sequence) } : {}),
      },
    ],
    category_ladders: CATEGORY_LADDERS,
    // Rounded to whole minutes, matching Audible's `runtime_length_min`.
    runtime_length_min: Math.round(totalSeconds / 60),
    // Chapter marks live in the MP3 itself; this mirrors them so the metadata
    // fallback path yields the same result if the audio is ever replaced.
    ChapterInfo: {
      brandIntroDurationMs: 0,
      brandOutroDurationMs: 0,
      is_accurate: true,
      runtime_length_ms: Math.round(totalSeconds * 1000),
      runtime_length_sec: Math.round(totalSeconds),
      chapters: (() => {
        let cursorMs = 0;
        return tracks.map((track) => {
          const startMs = Math.round(cursorMs);
          const lengthMs = Math.round(track.durationSeconds * 1000);
          cursorMs = startMs + lengthMs;
          return {
            chapters: null,
            length_ms: lengthMs,
            start_offset_ms: startMs,
            start_offset_sec: Math.round(startMs / 1000),
            title: track.title,
          };
        });
      })(),
    },
  };
}

async function prepareBook(
  spec: BookSpec,
  srcRoot: string,
  outRoot: string,
  opts: { dryRun: boolean; force: boolean }
): Promise<void> {
  const bookDir = path.join(srcRoot, spec.folder);
  const { tracks, excluded } = await collectTracks(bookDir);

  const totalSeconds = tracks.reduce((sum, t) => sum + t.durationSeconds, 0);
  // Sibling books use `Title [ASIN]/` holding `Title: Subtitle [ASIN].*`.
  const subtitle = subtitleFor(spec);
  const stem = subtitle
    ? `${spec.title}: ${subtitle} [${spec.asin}]`
    : `${spec.title} [${spec.asin}]`;
  const outDir = path.join(outRoot, `${spec.title} [${spec.asin}]`);

  console.log(`\n📖 ${spec.title} [${spec.asin}]`);
  console.log(
    `   ${tracks.length} tracks → ${(totalSeconds / 3600).toFixed(2)} h ` +
      `(${Math.round(totalSeconds / 60)} min)`
  );
  if (excluded.length > 0) {
    console.log(`   excluded: ${excluded.join(', ')}`);
  }
  if (spec.sequence === null) {
    console.log(`   ⚠️  no series sequence set — will import unordered`);
  }

  if (opts.dryRun) {
    console.log(`   (dry run) would write ${outDir}`);
    return;
  }

  const audioOut = path.join(outDir, `${stem}.mp3`);
  if (!opts.force) {
    const exists = await fs
      .access(audioOut)
      .then(() => true)
      .catch(() => false);
    if (exists) {
      console.log(`   ⏭️  already prepared, skipping (--force to rebuild)`);
      return;
    }
  }

  await fs.mkdir(outDir, { recursive: true });

  // Scratch files go next to the output so a partial run is easy to clear.
  const listPath = path.join(outDir, '.concat.txt');
  const metaPath = path.join(outDir, '.chapters.txt');
  await fs.writeFile(listPath, buildConcatList(tracks), 'utf-8');
  await fs.writeFile(metaPath, buildChapterMetadata(tracks), 'utf-8');

  try {
    console.log(`   merging…`);
    await execFileAsync(
      'ffmpeg',
      [
        '-hide_banner',
        '-loglevel',
        'error',
        '-f',
        'concat',
        '-safe',
        '0',
        '-i',
        listPath,
        '-i',
        metaPath,
        '-map_metadata',
        '1',
        '-map',
        '0:a',
        '-c',
        'copy',
        // Concatenated MP3s carry per-file timestamps; rebuilding them keeps
        // the muxer from rejecting non-monotonic input at each boundary.
        '-fflags',
        '+genpts',
        '-y',
        audioOut,
      ],
      { maxBuffer: 10 * 1024 * 1024 }
    );

    // Verify the merge: chapter count and duration must match the inputs.
    const { stdout } = await execFileAsync('ffprobe', [
      '-v',
      'quiet',
      '-print_format',
      'json',
      '-show_chapters',
      '-show_format',
      audioOut,
    ]);
    const probe = JSON.parse(stdout) as {
      chapters?: unknown[];
      format?: { duration?: string };
    };
    const chapterCount = probe.chapters?.length ?? 0;
    const outSeconds = parseFloat(probe.format?.duration ?? '');
    const drift = Math.abs(outSeconds - totalSeconds);

    if (chapterCount !== tracks.length) {
      throw new Error(`chapter count mismatch: wrote ${tracks.length}, read back ${chapterCount}`);
    }
    if (!(drift < 2)) {
      throw new Error(
        `duration drift ${drift.toFixed(2)}s (expected ${totalSeconds.toFixed(2)}s, ` +
          `got ${outSeconds.toFixed(2)}s)`
      );
    }
    console.log(`   ✅ ${chapterCount} chapters, drift ${drift.toFixed(3)}s`);
  } finally {
    await fs.rm(listPath, { force: true });
    await fs.rm(metaPath, { force: true });
  }

  await fs.copyFile(path.join(bookDir, 'cover.jpg'), path.join(outDir, `${stem}.jpg`));

  const metadata = buildMetadataJson(spec, tracks, totalSeconds);
  await fs.writeFile(
    path.join(outDir, `${stem}.metadata.json`),
    JSON.stringify(metadata, null, 2) + '\n',
    'utf-8'
  );

  console.log(`   → ${outDir}`);
}

async function main() {
  const argv = process.argv.slice(2);
  const flag = (name: string) => argv.includes(name);
  const value = (name: string) => {
    const i = argv.indexOf(name);
    return i >= 0 ? argv[i + 1] : undefined;
  };

  const srcRoot = value('--src') ?? DEFAULT_SRC;
  const outRoot = value('--out') ?? DEFAULT_OUT;
  const opts = { dryRun: flag('--dry-run'), force: flag('--force') };

  console.log(`📂 source: ${srcRoot}`);
  console.log(`📂 output: ${outRoot}${opts.dryRun ? '  (dry run)' : ''}`);

  let ok = 0;
  const failures: string[] = [];

  for (const spec of BOOKS) {
    try {
      await prepareBook(spec, srcRoot, outRoot, opts);
      ok++;
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      console.error(`   ❌ ${spec.title}: ${message}`);
      failures.push(spec.title);
    }
  }

  console.log(`\n📊 prepared ${ok}/${BOOKS.length}`);
  if (failures.length > 0) {
    console.log(`   failed: ${failures.join(', ')}`);
    process.exitCode = 1;
    return;
  }
  if (!opts.dryRun) {
    console.log(`\nNext: npm run import`);
  }
}

main().catch((error) => {
  console.error('💥 fatal:', error);
  process.exit(1);
});
