import { randomUUID } from 'node:crypto';
import { NextRequest } from 'next/server';
import { GET as verify } from '@/app/api/auth/mobile/verify/route';
import { GET as getLibrary } from '@/app/api/library/route';
import { requireAdmin } from '@/lib/admin-auth';
import { prisma } from '@/lib/db';
import { generateAccessToken } from '@/lib/jwt';

jest.mock('next-auth');

it('revokes the same mobile credential across verification, library and admin access on deletion', async () => {
  const account = await prisma.user.create({
    data: { username: randomUUID(), passwordHash: 'unused', isAdmin: true },
  });
  try {
    const token = await generateAccessToken(account.id, account.username);
    const request = (path: string) =>
      new NextRequest('http://localhost' + path, { headers: { authorization: 'Bearer ' + token } });

    expect(await (await verify(request('/api/auth/mobile/verify'))).json()).toEqual({
      valid: true,
      user: { id: account.id, username: account.username },
    });
    expect((await getLibrary(request('/api/library'))).status).toBe(200);
    expect((await requireAdmin(request('/api/admin/health'))).user?.isAdmin).toBe(true);

    await prisma.user.delete({ where: { id: account.id } });

    const verdict = await verify(request('/api/auth/mobile/verify'));
    expect(verdict.status).toBe(200);
    expect(await verdict.json()).toEqual({ valid: false, user: null });
    expect((await getLibrary(request('/api/library'))).status).toBe(401);
    expect((await requireAdmin(request('/api/admin/health'))).error?.status).toBe(401);
  } finally {
    await prisma.user.deleteMany({ where: { id: account.id } });
  }
});
