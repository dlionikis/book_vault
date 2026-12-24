import { NextRequest, NextResponse } from 'next/server';
import { getServerSession } from 'next-auth';
import { authOptions } from '@/lib/auth';
import { getBearerAccount } from '@/lib/api-auth';

interface AdminUser {
  id: string;
  username: string;
  isAdmin: boolean;
}

type AdminAuthResult = { user: AdminUser; error: null } | { user: null; error: NextResponse };

/**
 * Require admin privileges for an API route.
 * Supports both web sessions (reads isAdmin from JWT) and Bearer tokens (queries DB).
 */
export async function requireAdmin(request: NextRequest): Promise<AdminAuthResult> {
  // Try web session first (the NextAuth JWT callback refreshes isAdmin)
  const session = await getServerSession(authOptions);
  if (session?.user) {
    if (!session.user.isAdmin) {
      return {
        user: null,
        error: NextResponse.json({ error: 'Forbidden: admin access required' }, { status: 403 }),
      };
    }
    return {
      user: {
        id: session.user.id,
        username: session.user.username ?? session.user.email,
        isAdmin: true,
      },
      error: null,
    };
  }

  // Try Bearer token (mobile) - must query DB for isAdmin
  const mobileUser = await getBearerAccount(request);
  if (!mobileUser) {
    return {
      user: null,
      error: NextResponse.json({ error: 'Unauthorized' }, { status: 401 }),
    };
  }

  if (!mobileUser.isAdmin) {
    return {
      user: null,
      error: NextResponse.json({ error: 'Forbidden: admin access required' }, { status: 403 }),
    };
  }

  return {
    user: mobileUser,
    error: null,
  };
}
