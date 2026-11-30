import { mockDeep, mockReset, type DeepMockProxy } from 'jest-mock-extended';
import { type PrismaClient } from '@/lib/generated/prisma/client';
import fs from 'fs/promises';

jest.mock('@/lib/db', () => ({ prisma: mockDeep<PrismaClient>() }));
jest.mock('fs/promises');
jest.mock('dotenv/config', () => ({}));
jest.mock('@/scripts/import-libation', () => ({ importBook: jest.fn() }));

import { prisma } from '@/lib/db';
import { importBook } from '@/scripts/import-libation';
import { productionDbCommand } from '@/scripts/import-production-db';

const prismaMock = prisma as unknown as DeepMockProxy<PrismaClient>;
const folder = 'Book [B09D1XMPT3]';
const record = {
  asin: 'B09D1XMPT3',
  audioUrl: `${folder}/audio.m4b`,
  coverUrl: `${folder}/cover.jpg`,
};
const args = ['import', '/archive', folder, 'book.metadata.json', 'audio.m4b', 'cover.jpg'];

beforeEach(() => {
  jest.clearAllMocks();
  mockReset(prismaMock);
  jest.mocked(fs.readFile).mockResolvedValue(
    JSON.stringify({
      asin: record.asin,
      title: 'Book',
      authors: [],
      narrators: [],
      series: [],
      publisher_name: 'Audible publisher',
    })
  );
});

it('passes the actual archive root and metadata filename, verifies paths, and never seeds users', async () => {
  prismaMock.book.findUnique.mockResolvedValue(record as never);
  await expect(productionDbCommand(args)).resolves.toEqual(record);
  expect(importBook).toHaveBeenCalledWith(
    expect.objectContaining({ asin: record.asin, publisher: 'Audible publisher' }),
    `/archive/${folder}`,
    'audio.m4b',
    'cover.jpg',
    '/archive',
    'book.metadata.json'
  );
  expect(prismaMock.user.create).not.toHaveBeenCalled();
  expect(prismaMock.user.update).not.toHaveBeenCalled();
});

it('rejects an existing ASIN whose stored media paths differ', async () => {
  prismaMock.book.findUnique.mockResolvedValue({ ...record, audioUrl: 'elsewhere.m4b' } as never);
  await expect(productionDbCommand(args)).rejects.toThrow('Existing database paths conflict');
});

it('rejects a missing database confirmation', async () => {
  prismaMock.book.findUnique.mockResolvedValue(null);
  await expect(productionDbCommand(args)).rejects.toThrow('Existing database paths conflict');
});

it('rejects traversal before reading files or importing', async () => {
  await expect(
    productionDbCommand(['import', '/archive', '../escape', ...args.slice(3)])
  ).rejects.toThrow('Expected a single filename');
  expect(fs.readFile).not.toHaveBeenCalled();
  expect(importBook).not.toHaveBeenCalled();
});

it('lists only the catalog fields needed for import planning', async () => {
  prismaMock.book.findMany.mockResolvedValue([record] as never);
  await expect(productionDbCommand(['list'])).resolves.toEqual([record]);
  expect(prismaMock.book.findMany).toHaveBeenCalledWith({
    select: { asin: true, audioUrl: true, coverUrl: true },
  });
});
