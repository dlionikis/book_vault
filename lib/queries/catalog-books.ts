/**
 * Catalog + personal-library book listings.
 *
 * The web pages query Prisma directly. Both lists and counts exclude hidden books.
 *
 * See docs/hidden-books.md.
 */

import { Prisma } from '@/lib/generated/prisma/client';
import { prisma } from '@/lib/db';
import { BOOK_INCLUDE, VISIBLE_BOOK_WHERE, transformBook } from '@/lib/book-transformer';
import { Book } from '@/lib/types';

export interface CatalogBooksResult {
  books: Book[];
  total: number;
}

type CatalogPage = { skip: number; limit: number; sort?: string };

// A book may have multiple credits and the join tables have no primary-credit
// field. Use the alphabetically first label as its key in the selected sort.
const creditLabels = {
  author: Prisma.sql`SELECT ba.book_id, a.name AS label
    FROM book_authors ba JOIN authors a ON a.id = ba.author_id`,
  narrator: Prisma.sql`SELECT bn.book_id, n.name AS label
    FROM book_narrators bn JOIN narrators n ON n.id = bn.narrator_id`,
  series: Prisma.sql`SELECT bs.book_id, s.title AS label
    FROM book_series bs JOIN series s ON s.id = bs.series_id`,
};

async function getCatalogPage({ skip, limit, sort }: CatalogPage) {
  if (sort !== 'author' && sort !== 'narrator' && sort !== 'series') {
    return prisma.book.findMany({
      where: VISIBLE_BOOK_WHERE,
      skip,
      take: limit,
      include: BOOK_INCLUDE,
      orderBy: [{ title: 'asc' }, { id: 'asc' }],
    });
  }

  // Prisma cannot order books by a to-many relation's name. Page the distinct
  // book IDs in SQL before fetching relations and signing media URLs.
  const page = await prisma.$queryRaw<{ id: string }[]>`
    SELECT b.id
    FROM books b
    LEFT JOIN (${creditLabels[sort]}) credit ON credit.book_id = b.id
    WHERE b.hidden_at IS NULL
    GROUP BY b.id
    ORDER BY MIN(credit.label) ASC NULLS FIRST, b.title, b.id
    LIMIT ${limit} OFFSET ${skip}
  `;
  const ids = page.map(({ id }) => id);
  const books = await prisma.book.findMany({
    where: { ...VISIBLE_BOOK_WHERE, id: { in: ids } },
    include: {
      ...BOOK_INCLUDE,
      // Match the first displayed credit to the SQL key.
      ...(sort === 'author' && {
        authors: { ...BOOK_INCLUDE.authors, orderBy: { author: { name: 'asc' } } },
      }),
      ...(sort === 'narrator' && {
        narrators: { ...BOOK_INCLUDE.narrators, orderBy: { narrator: { name: 'asc' } } },
      }),
      ...(sort === 'series' && {
        series: { ...BOOK_INCLUDE.series, orderBy: { series: { title: 'asc' } } },
      }),
    },
  });
  const rank = new Map(ids.map((id, index) => [id, index]));
  return books.sort((a, b) => rank.get(a.id)! - rank.get(b.id)!);
}

/** One page of the visible web catalog in the requested order. */
export async function getCatalogBooks(opts: CatalogPage): Promise<CatalogBooksResult> {
  const [books, total] = await Promise.all([
    getCatalogPage(opts),
    // Counted with the same filter — a bare count() reports hidden books and
    // leaves the last page of the grid short.
    prisma.book.count({ where: { ...VISIBLE_BOOK_WHERE } }),
  ]);

  return {
    books: await Promise.all(books.map((book) => transformBook(book))),
    total,
  };
}

/** A user's library rows (visible books only), newest addition first. */
export async function getLibraryListBooks(userId: string) {
  const library = await prisma.userList.findFirst({
    where: { userId, name: 'My Library' },
  });

  if (!library) return { library: null, listBooks: [] };

  // Hiding a book removes it from the shelf but does NOT delete the
  // user_list_books row — clearing hidden_at brings it back untouched.
  const listBooks = await prisma.userListBook.findMany({
    where: { listId: library.id, book: VISIBLE_BOOK_WHERE },
    include: { book: { include: BOOK_INCLUDE } },
    orderBy: { addedAt: 'desc' },
  });

  return { library, listBooks };
}
