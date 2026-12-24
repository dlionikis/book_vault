import { NextRequest, NextResponse } from 'next/server';
import { getServerSession } from 'next-auth';
import { authOptions, getAuthUserFromRequest } from '@/lib/auth';
import { prisma } from '@/lib/db';

export interface AuthedUser {
  id: string;
  username: string;
}

export type RequireUserResult =
  { user: AuthedUser; error?: never } | { user?: never; error: NextResponse };

/** Resolve a verified token to a current account. Admin privileges always come from the database. */
export async function getBearerAccount(request: NextRequest) {
  const identity = await getAuthUserFromRequest(request);
  if (!identity) return null;

  const account = await prisma.user.findUnique({
    where: { id: identity.id },
    select: { isAdmin: true },
  });
  return account ? { ...identity, isAdmin: account.isAdmin } : null;
}

/**
 * Require an authenticated user for an API route.
 * Dual auth: web session cookie OR mobile Bearer token.
 *
 * Mirrors requireAdmin's discriminated-union shape (lib/admin-auth.ts):
 *
 * ```typescript
 * const auth = await requireUser(request);
 * if (auth.error) return auth.error;
 * const user = auth.user;
 * ```
 */
export async function requireUser(request: NextRequest): Promise<RequireUserResult> {
  const session = await getServerSession(authOptions);
  if (session?.user) {
    return { user: session.user as AuthedUser };
  }

  const account = await getBearerAccount(request);
  if (!account) {
    return { error: NextResponse.json({ error: 'Unauthorized' }, { status: 401 }) };
  }

  return { user: { id: account.id, username: account.username } };
}
