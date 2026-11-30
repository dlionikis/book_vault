/** Database bridge for import_pipeline.py. Never seeds users. */
import 'dotenv/config';
import fs from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';
import { prisma } from '@/lib/db';
import { importBook, type LibationMetadata } from './import-libation';

const selection = { asin: true, audioUrl: true, coverUrl: true } as const;

export async function productionDbCommand(args: string[]) {
  const [command, root, folder, metadataFile, audioFile, coverFile] = args;
  if (command === 'list') {
    return prisma.book.findMany({ select: selection });
  }
  if (command !== 'import' || !root || !folder || !metadataFile || !audioFile || !coverFile) {
    throw new Error('Expected list, or import ROOT FOLDER METADATA AUDIO COVER');
  }
  for (const name of [folder, metadataFile, audioFile, coverFile]) {
    if (name !== path.basename(name) || name === '.' || name === '..') {
      throw new Error('Expected a single filename or folder name');
    }
  }
  const folderPath = path.join(root, folder);
  const metadata: LibationMetadata = JSON.parse(
    await fs.readFile(path.join(folderPath, metadataFile), 'utf8')
  );
  metadata.publisher ||= metadata.publisher_name;
  await importBook(metadata, folderPath, audioFile, coverFile, root, metadataFile);
  const book = await prisma.book.findUnique({
    where: { asin: metadata.asin },
    select: selection,
  });
  if (
    book?.audioUrl !== path.join(folder, audioFile) ||
    book?.coverUrl !== path.join(folder, coverFile)
  ) {
    throw new Error(`Existing database paths conflict for ${metadata.asin}; source retained`);
  }
  return book;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  productionDbCommand(process.argv.slice(2))
    .then((result) => console.log(`BOOKVAULT_RESULT=${JSON.stringify(result)}`))
    .catch((error: unknown) => {
      console.error(error instanceof Error ? error.message : error);
      process.exitCode = 1;
    })
    .finally(() => prisma.$disconnect());
}
