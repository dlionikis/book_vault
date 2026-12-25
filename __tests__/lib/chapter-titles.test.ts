import fs from 'fs/promises';
import os from 'os';
import path from 'path';
import { execFile } from 'child_process';
import {
  extractChaptersBestMethod,
  extractChaptersFromAudibleMetadata,
  extractChaptersFromCueFile,
} from '@/lib/audio-metadata';

jest.mock('child_process', () => ({ execFile: jest.fn() }));

describe('imported chapter titles', () => {
  let dir: string;
  beforeEach(async () => {
    dir = await fs.mkdtemp(path.join(os.tmpdir(), 'bookvault-chapters-'));
  });
  afterEach(async () => {
    await fs.rm(dir, { recursive: true, force: true });
  });

  it('matches CUE titles to timed markers and preserves chapter order and boundaries', async () => {
    const cue =
      'TRACK 01 AUDIO\nTITLE "Opening Credits"\nINDEX 01 00:00:00\n' +
      'TRACK 02 AUDIO\nTITLE "Chapter 1"\nINDEX 01 00:04:00\n' +
      'TRACK 03 AUDIO\nTITLE "Afterword"\nINDEX 01 00:15:00';
    const file = path.join(dir, 'book.cue');
    await fs.writeFile(file, cue);
    const chapters = [
      { id: 1, start_time: '0', end_time: '4.008' },
      { id: 2, start_time: '4.008', end_time: '7' },
      {
        id: 11,
        start_time: '7',
        end_time: '10',
        tags: { title: 'Chapter 9.5 – Status Screens\t' },
      },
      { id: 12, start_time: '10', end_time: '16' },
    ];
    (execFile as unknown as jest.Mock).mockImplementation((_cmd, _args, _options, callback) => {
      callback(null, { stdout: JSON.stringify({ chapters }) });
    });
    const result = await extractChaptersBestMethod(path.join(dir, 'book.m4b'));
    expect(result.map((ch) => [ch.chapterNumber, ch.title, ch.startTime, ch.endTime])).toEqual([
      [1, 'Opening Credits', 0, 4.008],
      [2, 'Chapter 1', 4.008, 7],
      [3, 'Chapter 9.5 – Status Screens', 7, 10],
      [4, 'Track 4', 10, 16],
    ]);
  });

  it('keeps untitled CUE entries in sequence and preserves an explicit chapter zero', async () => {
    const cue = path.join(dir, 'book.cue');
    await fs.writeFile(
      cue,
      'TRACK 01 AUDIO\nTITLE "Chapter 0"\nINDEX 01 00:00:00\n' +
        'TRACK 02 AUDIO\nINDEX 01 00:01:00\nTRACK 03 AUDIO\nTITLE "Part Two"\nINDEX 01 00:02:00'
    );
    const tracks = await extractChaptersFromCueFile(cue, 3);
    expect(tracks?.map((track) => [track.title, track.duration])).toEqual([
      ['Chapter 0', 1],
      ['Track 2', 1],
      ['Part Two', 1],
    ]);
  });

  it('uses the same title policy for Audible metadata', async () => {
    const file = path.join(dir, 'book.metadata.json');
    await fs.writeFile(
      file,
      JSON.stringify({
        ChapterInfo: {
          brandIntroDurationMs: 0,
          chapters: ['Recap', '  ', 'One. The Basics\t'].map((title, i) => ({
            title,
            start_offset_ms: i * 1000,
            length_ms: 1000,
          })),
        },
      })
    );
    const tracks = await extractChaptersFromAudibleMetadata(file);
    expect(tracks?.map((track) => track.title)).toEqual(['Recap', 'Track 2', 'One. The Basics']);
  });
});
