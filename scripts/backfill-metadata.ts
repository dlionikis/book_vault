/**
 * Write `*.metadata.json` sidecars for Libation folders that are missing one.
 *
 * Libation normally exports a metadata sidecar alongside each book. When that
 * export doesn't happen, `npm run import` skips the folder outright — it keys
 * off `*.metadata.json` and has no fallback. The audio itself is not the
 * problem: these M4Bs carry full Audible tags (title, author, narrator, series,
 * part, description, publisher, ASIN) and embedded chapter marks.
 *
 * This reads those embedded tags and writes the subset of the Libation schema
 * the importer consumes. Source files are never modified — only a new sidecar
 * is added to the folder.
 *
 * Series/author/narrator identity is matched to the rows the library already
 * has by reading sibling books' sidecars in the same series, so a backfilled
 * book attaches to its existing series instead of creating a duplicate.
 *
 * Usage:
 *   npx tsx scripts/backfill-metadata.ts [--dir DIR] [--dry-run] [--force]
 */

import 'dotenv/config';
import { execFile } from 'child_process';
import fs from 'fs/promises';
import path from 'path';
import { promisify } from 'util';

const execFileAsync = promisify(execFile);

const DEFAULT_DIR =
  process.env.LIBATION_PATH || process.env.MEDIA_DATA_PATH || path.join(process.cwd(), 'test-data');

/**
 * Audible category IDs, keyed by the ladder path they terminate. Taken from the
 * sidecars already in the library so backfilled books land on the same category
 * rows rather than creating parallel ones.
 */
const CATEGORY_IDS: Record<string, string> = {
  'Science Fiction & Fantasy': '18580606011',
  'Science Fiction & Fantasy > Fantasy': '18580607011',
  'Science Fiction & Fantasy > Fantasy > Epic': '18580615011',
  'Science Fiction & Fantasy > Fantasy > Action & Adventure': '18580608011',
  'Science Fiction & Fantasy > Fantasy > Dragons & Mythical Creatures': '18580613011',
  'Science Fiction & Fantasy > Science Fiction': '18580628011',
  'Science Fiction & Fantasy > Science Fiction > Adventure': '18580629011',
  'Science Fiction & Fantasy > Science Fiction > First Contact': '18580636011',
  'Science Fiction & Fantasy > Science Fiction > Post-Apocalyptic': '18580643011',
};

/**
 * Ladders assigned per book, matching what the sibling volumes in each series
 * already carry. `genre` tags in the M4B are free text ("Action & Adventure,
 * Dragons & Mythical Creatures") and don't map cleanly onto Audible's tree, so
 * the series' established ladders are the more reliable source.
 */
const LADDERS: Record<string, string[][]> = {
  // Millennial Mage — books 8-10 and 12 carry Action & Adventure and Epic.
  B0HG92BY65: [
    ['Science Fiction & Fantasy', 'Fantasy', 'Action & Adventure'],
    ['Science Fiction & Fantasy', 'Fantasy', 'Epic'],
  ],
  // Welcome to the Multiverse — the series' steady pair across books 1-10.
  B0GNCJTJTK: [
    ['Science Fiction & Fantasy', 'Science Fiction', 'First Contact'],
    ['Science Fiction & Fantasy', 'Science Fiction', 'Post-Apocalyptic'],
  ],
  // Bog Standard Isekai — every prior book is plain Fantasy.
  B0HBCVNYBC: [['Science Fiction & Fantasy', 'Fantasy']],
  // Wild Era — new to the library, so these come from each book's genre tags.
  B0F55GK6DK: [
    ['Science Fiction & Fantasy', 'Science Fiction', 'First Contact'],
    ['Science Fiction & Fantasy', 'Fantasy', 'Epic'],
  ],
  B0G5SC7B49: [
    ['Science Fiction & Fantasy', 'Fantasy', 'Action & Adventure'],
    ['Science Fiction & Fantasy', 'Science Fiction', 'First Contact'],
  ],
  B0GBZYJHRG: [['Science Fiction & Fantasy', 'Fantasy', 'Action & Adventure']],
  B0H5L5BHT6: [
    ['Science Fiction & Fantasy', 'Fantasy', 'Action & Adventure'],
    ['Science Fiction & Fantasy', 'Fantasy', 'Dragons & Mythical Creatures'],
  ],
};

/**
 * ASINs for the series and authors these books belong to, read off the sibling
 * sidecars. The importer matches an author by ASIN before name, so supplying
 * these prevents a second "J.L. Mullins" row when the tag spells the name
 * differently than the existing row does.
 */
const SERIES_ASINS: Record<string, string> = {
  'Millennial Mage': 'B0C2TYJCXF',
  'Welcome to the Multiverse': 'B0CKL9YTHB',
  'Bog Standard Isekai': 'B0D5YXL6L5',
};

/**
 * Titles that override the file's `title` tag. Wild Era book 1 folds its
 * subtitle into the title tag ("Wild Era: A LitRPG Progression Epic") while
 * books 2-4 use a bare "Wild Era N"; left alone it sorts away from its series.
 */
const TITLE_OVERRIDES: Record<string, string> = {
  B0F55GK6DK: 'Wild Era',
};

const AUTHOR_ASINS: Record<string, string> = {
  'J.L. Mullins': 'B0BTJV74WL',
  'Sean Oswald': 'B082P3914C',
  'Miles English': 'B09WB57G1B',
};

interface AudioTags {
  title?: string;
  artist?: string;
  composer?: string;
  comment?: string;
  date?: string;
  SERIES?: string;
  PART?: string;
  SUBTITLE?: string;
  PUBLISHER?: string;
  AUDIBLE_ASIN?: string;
  LANGUAGE?: string;
  [key: string]: string | undefined;
}

interface Probe {
  tags: AudioTags;
  durationSeconds: number;
  chapterCount: number;
}

async function probe(filePath: string): Promise<Probe> {
  const { stdout } = await execFileAsync(
    'ffprobe',
    ['-v', 'quiet', '-print_format', 'json', '-show_format', '-show_chapters', filePath],
    { maxBuffer: 32 * 1024 * 1024 }
  );
  const data = JSON.parse(stdout) as {
    format?: { duration?: string; tags?: AudioTags };
    chapters?: unknown[];
  };

  const duration = parseFloat(data.format?.duration ?? '');
  if (!Number.isFinite(duration)) {
    throw new Error(`could not read duration from ${path.basename(filePath)}`);
  }

  // ffprobe preserves tag case from the container; normalize so lookups are
  // predictable across files written by different Audible pipelines.
  const raw = data.format?.tags ?? {};
  const tags: AudioTags = {};
  for (const [key, value] of Object.entries(raw)) {
    tags[key] = value;
    tags[key.toUpperCase()] = value;
    tags[key.toLowerCase()] = value;
  }

  return { tags, durationSeconds: duration, chapterCount: data.chapters?.length ?? 0 };
}

/** Split a multi-valued Audible credit tag ("A, B & C") into separate names. */
function splitNames(value: string | undefined): string[] {
  if (!value) return [];
  return value
    .split(/,|\s+&\s+|\s+and\s+/i)
    .map((s) => s.trim())
    .filter(Boolean);
}

/** The ASIN in the folder name is authoritative; the tag is a cross-check. */
function asinFromFolder(folderName: string): string | undefined {
  return /\[([A-Z0-9]{10})\]\s*$/.exec(folderName)?.[1];
}

function buildMetadata(asin: string, p: Probe) {
  const t = p.tags;

  const seriesTitle = t.SERIES?.trim();
  const part = t.PART?.trim();

  const ladders = LADDERS[asin] ?? [];
  const categoryLadders = ladders.map((ladder) => ({
    root: 'Genres',
    ladder: ladder.map((name, i) => {
      const key = ladder.slice(0, i + 1).join(' > ');
      const id = CATEGORY_IDS[key];
      if (!id) throw new Error(`no Audible category id mapped for "${key}"`);
      return { id, name };
    }),
  }));

  const authors = splitNames(t.artist).map((name) => ({
    name,
    ...(AUTHOR_ASINS[name] ? { asin: AUTHOR_ASINS[name] } : {}),
  }));
  const narrators = splitNames(t.composer).map((name) => ({ name }));

  return {
    asin,
    title: TITLE_OVERRIDES[asin] ?? t.title?.trim() ?? '',
    ...(t.SUBTITLE?.trim() ? { subtitle: t.SUBTITLE.trim() } : {}),
    authors,
    narrators,
    series: seriesTitle
      ? [
          {
            title: seriesTitle,
            ...(part ? { sequence: part } : {}),
            ...(SERIES_ASINS[seriesTitle] ? { asin: SERIES_ASINS[seriesTitle] } : {}),
          },
        ]
      : [],
    ...(t.comment?.trim() ? { publisher_summary: t.comment.trim() } : {}),
    category_ladders: categoryLadders,
    runtime_length_min: Math.round(p.durationSeconds / 60),
    // The tag carries only a year; Jan 1 is the least-wrong point in it.
    ...(t.date?.trim() ? { release_date: `${t.date.trim().slice(0, 4)}-01-01` } : {}),
    ...(t.PUBLISHER?.trim() ? { publisher: t.PUBLISHER.trim() } : {}),
    ...(t.LANGUAGE?.trim() ? { language: t.LANGUAGE.trim().toLowerCase() } : {}),
  };
}

async function backfillFolder(
  dir: string,
  folderName: string,
  opts: { dryRun: boolean; force: boolean }
): Promise<'written' | 'skipped' | 'has-metadata'> {
  const folderPath = path.join(dir, folderName);
  const files = await fs.readdir(folderPath);

  const existing = files.find((f) => f.endsWith('.metadata.json'));
  if (existing && !opts.force) return 'has-metadata';

  const audioFile = files.find((f) => f.endsWith('.m4b') || f.endsWith('.mp3'));
  if (!audioFile) {
    throw new Error('no audio file in folder');
  }

  const asin = asinFromFolder(folderName);
  if (!asin) {
    throw new Error(`no ASIN in folder name`);
  }

  const p = await probe(path.join(folderPath, audioFile));
  const metadata = buildMetadata(asin, p);

  const tagAsin = p.tags.AUDIBLE_ASIN?.trim();
  if (tagAsin && tagAsin !== asin) {
    throw new Error(`ASIN mismatch: folder says ${asin}, tag says ${tagAsin}`);
  }

  if (!metadata.title) throw new Error('no title tag in audio file');
  if (metadata.authors.length === 0) throw new Error('no artist (author) tag in audio file');

  // The importer reads chapters from the audio first and the CUE second; this
  // sidecar carries none, so one of those must be able to supply them.
  const hasCue = files.some((f) => f.endsWith('.cue'));
  if (p.chapterCount === 0 && !hasCue) {
    console.log(`   ⚠️  no embedded chapters and no .cue — will import chapterless`);
  }

  // Match the sibling naming convention: the sidecar shares the audio stem.
  const stem = path.parse(audioFile).name;
  const outPath = path.join(folderPath, `${stem}.metadata.json`);

  const series = metadata.series[0];
  console.log(`\n📖 ${metadata.title} [${asin}]`);
  console.log(`   author:   ${metadata.authors.map((a) => a.name).join(', ')}`);
  console.log(`   narrator: ${metadata.narrators.map((n) => n.name).join(', ') || '—'}`);
  console.log(
    `   series:   ${series ? `${series.title}${series.sequence ? ` #${series.sequence}` : ''}` : '—'}`
  );
  console.log(
    `   ${metadata.runtime_length_min} min, ${p.chapterCount} chapters, ` +
      `${metadata.category_ladders.length} ladder(s)`
  );

  if (opts.dryRun) {
    console.log(`   (dry run) would write ${path.basename(outPath)}`);
    return 'skipped';
  }

  await fs.writeFile(outPath, JSON.stringify(metadata, null, 2) + '\n', 'utf-8');
  console.log(`   ✅ wrote ${path.basename(outPath)}`);
  return 'written';
}

async function main() {
  const argv = process.argv.slice(2);
  const flag = (name: string) => argv.includes(name);
  const value = (name: string) => {
    const i = argv.indexOf(name);
    return i >= 0 ? argv[i + 1] : undefined;
  };

  const dir = value('--dir') ?? DEFAULT_DIR;
  const opts = { dryRun: flag('--dry-run'), force: flag('--force') };

  console.log(`📂 scanning: ${dir}${opts.dryRun ? '  (dry run)' : ''}`);

  const entries = await fs.readdir(dir, { withFileTypes: true });
  const folders = entries.filter((e) => e.isDirectory()).map((e) => e.name);

  let written = 0;
  let alreadyHad = 0;
  const failures: string[] = [];

  for (const folderName of folders) {
    try {
      const result = await backfillFolder(dir, folderName, opts);
      if (result === 'written') written++;
      else if (result === 'has-metadata') alreadyHad++;
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      console.error(`\n❌ ${folderName}: ${message}`);
      failures.push(folderName);
    }
  }

  console.log(`\n📊 Backfill summary:`);
  console.log(`   ✅ Written: ${written}`);
  console.log(`   ⏭️  Already had metadata: ${alreadyHad}`);
  console.log(`   ❌ Failed: ${failures.length}`);
  if (failures.length > 0) {
    console.log(`      ${failures.join('\n      ')}`);
    process.exitCode = 1;
  }
}

main().catch((error) => {
  console.error('❌ Fatal error:', error);
  process.exitCode = 1;
});
