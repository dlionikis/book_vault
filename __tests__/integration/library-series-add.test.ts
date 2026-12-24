import { randomUUID } from 'node:crypto';
import { NextRequest } from 'next/server';
import { POST as addBook } from '@/app/api/library/route';
import { POST as addSeries } from '@/app/api/library/series/[seriesId]/route';
import { prisma } from '@/lib/db';
import { generateAccessToken } from '@/lib/jwt';

jest.mock('next-auth');

it('counts only new visible memberships across concurrent first additions and retries', async () => {
  const username = randomUUID();
  const user = await prisma.user.create({ data: { username, passwordHash: 'unused' } });
  const series = await prisma.series.create({ data: { title: username } });
  try {
    const books = await Promise.all(
      [false, false, true].map((hidden, sequence) =>
        prisma.book.create({
          data: {
            asin: randomUUID(),
            title: 'Volume ' + sequence,
            hiddenAt: hidden ? new Date() : null,
            series: { create: { seriesId: series.id, sequence } },
          },
        })
      )
    );
    const token = await generateAccessToken(user.id, username);
    const request = (path: string, body?: string) =>
      new NextRequest('http://localhost' + path, {
        method: 'POST',
        headers: { authorization: 'Bearer ' + token, 'content-type': 'application/json' },
        body,
      });
    const postSeries = () =>
      addSeries(request('/api/library/series/' + series.id), {
        params: Promise.resolve({ seriesId: series.id }),
      });

    const [single, seriesA, seriesB] = await Promise.all([
      addBook(request('/api/library', JSON.stringify({ bookId: books[0].id }))),
      postSeries(),
      postSeries(),
    ]);
    expect([200, 201]).toContain(single.status);
    expect([seriesA.status, seriesB.status]).toEqual([200, 200]);
    const results = await Promise.all([seriesA.json(), seriesB.json()]);
    expect(results.map((r) => r.total)).toEqual([2, 2]);
    expect(results[0].added + results[1].added + Number(single.status === 201)).toBe(2);
    expect(await (await postSeries()).json()).toEqual({
      added: 0,
      total: 2,
      message: 'Added 0 books to library',
    });

    const libraries = await prisma.userList.findMany({
      where: { userId: user.id },
      include: { books: true },
    });
    expect(libraries).toHaveLength(1);
    expect(libraries[0].books.map((b) => b.bookId).sort()).toEqual(
      [books[0].id, books[1].id].sort()
    );

    await prisma.book.updateMany({
      where: { series: { some: { seriesId: series.id } } },
      data: { hiddenAt: new Date() },
    });
    expect((await postSeries()).status).toBe(404);
  } finally {
    await prisma.book.deleteMany({ where: { series: { some: { seriesId: series.id } } } });
    await prisma.series.delete({ where: { id: series.id } });
    await prisma.user.delete({ where: { id: user.id } });
  }
});
