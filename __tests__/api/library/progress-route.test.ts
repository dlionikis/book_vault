import { NextRequest } from 'next/server';
import { GET } from '@/app/api/library/route';
import { requireUser } from '@/lib/api-auth';
import { prisma } from '@/lib/db';

jest.mock('@/lib/api-auth');
jest.mock('@/lib/db', () => ({
  prisma: {
    userList: { findFirst: jest.fn() },
    userListBook: { findMany: jest.fn() },
  },
}));

it('returns progress only from the signed-in reader and their visible library', async () => {
  (requireUser as jest.Mock).mockResolvedValue({ user: { id: 'reader' } });
  (prisma.userList.findFirst as jest.Mock).mockResolvedValue({ id: 'library' });
  const addedAt = new Date('2026-01-01T00:00:00Z');
  const progress = { positionSeconds: 90, completed: true, lastPlayed: addedAt };
  const metadata = {
    authors: [],
    narrators: [],
    categories: [],
    series: [],
    coverUrl: null,
    audioUrl: null,
  };
  (prisma.userListBook.findMany as jest.Mock).mockResolvedValue([
    { addedAt, book: { ...metadata, id: 'played', progress: [progress] } },
    { addedAt, book: { ...metadata, id: 'unplayed', progress: [] } },
  ]);

  const response = await GET(new NextRequest('http://localhost/api/library'));
  expect(response.status).toBe(200);
  expect(prisma.userList.findFirst).toHaveBeenCalledWith({
    where: { name: 'My Library', userId: 'reader' },
  });
  expect(prisma.userListBook.findMany).toHaveBeenCalledWith(
    expect.objectContaining({
      where: { listId: 'library', book: { hiddenAt: null } },
      include: {
        book: {
          include: expect.objectContaining({
            progress: {
              where: { userId: 'reader' },
              select: { positionSeconds: true, completed: true, lastPlayed: true },
            },
          }),
        },
      },
    })
  );
  expect((await response.json()).books).toMatchObject([
    { id: 'played', progress: { ...progress, lastPlayed: addedAt.toISOString() } },
    { id: 'unplayed', progress: { positionSeconds: 0, completed: false, lastPlayed: null } },
  ]);
});
