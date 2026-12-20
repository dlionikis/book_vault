import { NextRequest, NextResponse } from 'next/server';
import { requireUser } from '@/lib/api-auth';
import { prisma } from '@/lib/db';
import { BOOK_INCLUDE, VISIBLE_BOOK_WHERE, transformBook } from '@/lib/book-transformer';
import { buildPagination, parsePagination } from '@/lib/api-utils';
import { logger, withLogging } from '@/lib/logger';
import type { components } from '@/lib/api-types';

type Book = components['schemas']['Book'];

/**
 * GET /api/books
 *
 * List all audiobooks with pagination. Returns books with full metadata
 * including authors, narrators, series, and categories.
 *
 * Auth: Required
 * Query Parameters:
 *   - page: Page number (default: 1)
 *   - limit: Items per page (default: 20, max: 100)
 *   - sort: Sort order - "title" (default) or "recentlyAdded" (catalog creation date, newest first)
 *
 * For author/narrator/category/series-scoped listings use the entity detail
 * endpoints (/api/authors/{id} etc.), which return their books.
 *
 * Returns books and pagination (page, limit, total, pages). The recentlyAdded
 * sort also returns appliedSort so clients can detect support on this server.
 * Errors: 401 if not authenticated, 500 on server error
 *
 * @example
 * // Fetch page 2 with 10 books per page
 * fetch('/api/books?page=2&limit=10')
 */
export const GET = withLogging(async (request: NextRequest) => {
  // Check both auth methods
  const auth = await requireUser(request);
  if (auth.error) return auth.error;
  try {
    // parsePagination caps limit at 100 — an uncapped limit lets a single
    // request pull the entire library with all relations
    const searchParams = request.nextUrl.searchParams;
    const { page, limit, skip } = parsePagination(
      searchParams.get('page'),
      searchParams.get('limit')
    );

    const recentlyAdded = searchParams.get('sort') === 'recentlyAdded';

    // Fetch books with their relationships
    const [books, total] = await Promise.all([
      prisma.book.findMany({
        where: { ...VISIBLE_BOOK_WHERE },
        skip,
        take: limit,
        include: BOOK_INCLUDE,
        orderBy: recentlyAdded ? [{ createdAt: 'desc' }, { id: 'asc' }] : { title: 'asc' },
      }),
      prisma.book.count({ where: { ...VISIBLE_BOOK_WHERE } }),
    ]);

    // Transform the response to match OpenAPI Book schema
    // Note: transformBook is async (generates presigned URLs in production)
    const transformedBooks: Book[] = await Promise.all(books.map(transformBook));

    return NextResponse.json({
      books: transformedBooks,
      ...(recentlyAdded && { appliedSort: 'recentlyAdded' }),
      pagination: buildPagination(page, limit, total),
    });
  } catch (error) {
    logger.error('Error fetching books', { error: String(error) });
    return NextResponse.json({ error: 'Failed to fetch books' }, { status: 500 });
  }
});
