import { NextRequest } from 'next/server';
import { getServerSession } from 'next-auth';
import { GET } from '@/app/api/books/route';
import { prisma } from '@/lib/db';
import { importBook } from '@/scripts/import-libation';
import type { operations } from '@/lib/api-types';

jest.mock('next-auth');

type BooksPage = operations['listBooks']['responses'][200]['content']['application/json'];

async function catalog(query = ''): Promise<BooksPage> {
  const response = await GET(new NextRequest(`http://localhost/api/books?${query}`));
  expect(response.status).toBe(200);
  return response.json();
}

const asins = ['BVTRECENT1', 'BVTRECENT2', 'BVTRECENT3', 'BVTRECENT4', 'BVTRECENT5'];
const cleanup = () => prisma.book.deleteMany({ where: { asin: { in: asins } } });

beforeAll(async () => {
  await cleanup();
  jest.mocked(getServerSession).mockResolvedValue({ user: { id: 'recently-added-test' } });
  // Sort ahead of ordinary catalog fixtures; place the ID ties on different pages.
  const tie = new Date('2100-01-01Z');
  await prisma.book.createMany({
    data: [
      { asin: asins[0], title: '!!A', createdAt: tie, id: 'eeeeeeee-0000-0000-0000-000000000002' },
      { asin: asins[1], title: '!!B', createdAt: tie, id: 'eeeeeeee-0000-0000-0000-000000000001' },
      { asin: asins[2], title: '!!C', createdAt: new Date('2100-01-02Z') },
      {
        asin: asins[3],
        title: '!!Hidden',
        createdAt: new Date('2100-01-03Z'),
        hiddenAt: new Date(),
      },
    ],
  });
});

afterAll(cleanup);

it('sorts the visible catalog before pagination and uses book ID for timestamp ties', async () => {
  const query = 'sort=recentlyAdded&limit=2';
  const first = await catalog(`${query}&page=1`);
  const second = await catalog(`${query}&page=2`);
  expect(first.appliedSort).toBe('recentlyAdded');
  expect(first.books.map((book) => book.asin)).toEqual([asins[2], asins[1]]);
  expect(second.books[0].asin).toBe(asins[0]);
  expect(first.pagination).toMatchObject({ page: 1, limit: 2 });
  expect(second.pagination.page).toBe(2);
});

it.each(['', 'sort=title', 'sortBy=title'])(
  'preserves legacy catalog responses (%s)',
  async (query) => {
    const first = await catalog(query);
    expect(Object.keys(first).sort()).toEqual(['books', 'pagination']);
    expect(first.pagination).toMatchObject({ page: 1, limit: 20 });

    // Existing catalog titles can sort between the fixtures under the database collation.
    const fixtureAsins = (page: BooksPage) =>
      page.books.map((book) => book.asin).filter((asin) => asins.includes(asin));
    const found = fixtureAsins(first);
    for (let page = 2; page <= first.pagination.pages; page++) {
      found.push(...fixtureAsins(await catalog(`${query}&page=${page}`)));
    }
    expect(found).toEqual(asins.slice(0, 3));
  }
);

it('creates a catalog timestamp on import and preserves it across metadata edits and reimport', async () => {
  const metadata = {
    asin: asins[4],
    title: 'Recently Added Import Fixture',
    authors: [],
    narrators: [],
    series: [],
    release_date: '1990-01-01',
  };
  const runImport = () => importBook(metadata, '/archive/recent', undefined, undefined, '/archive');
  const where = { asin: metadata.asin };
  const started = Date.now();
  await runImport();
  const inserted = await prisma.book.findUniqueOrThrow({ where });
  expect(inserted.createdAt.getTime()).toBeGreaterThanOrEqual(started);
  expect(inserted.createdAt.getTime()).toBeLessThanOrEqual(Date.now());
  expect(inserted.releaseDate?.toISOString().slice(0, 10)).toBe('1990-01-01');

  await prisma.book.update({ where, data: { title: 'Edited title' } });
  await runImport();
  expect(await prisma.book.findUniqueOrThrow({ where })).toMatchObject({
    id: inserted.id,
    title: 'Edited title',
    createdAt: inserted.createdAt,
  });
});
