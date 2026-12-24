import { prisma } from '@/lib/db';

/** Add memberships atomically and return the number of newly inserted books. */
export function addBooksToLibrary(userId: string, bookIds: string[]): Promise<number> {
  return prisma.$transaction(async (tx) => {
    // List names are not unique. Serialize the two personal-library writers
    // per account so concurrent first additions both use the same list.
    await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR NO KEY UPDATE`;
    const where = { userId, name: 'My Library' };
    const library =
      (await tx.userList.findFirst({ where, select: { id: true } })) ??
      (await tx.userList.create({
        data: { ...where, description: 'Your personal audiobook library' },
        select: { id: true },
      }));

    const result = await tx.userListBook.createMany({
      data: bookIds.map((bookId) => ({ listId: library.id, bookId })),
      skipDuplicates: true,
    });
    return result.count;
  });
}
