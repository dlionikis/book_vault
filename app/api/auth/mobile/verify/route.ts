import { NextRequest, NextResponse } from 'next/server';
import { getBearerAccount } from '@/lib/api-auth';
import { withLogging } from '@/lib/logger';

export const GET = withLogging(async (request: NextRequest) => {
  try {
    const account = await getBearerAccount(request);
    return NextResponse.json({
      valid: Boolean(account),
      user: account ? { id: account.id, username: account.username } : null,
    });
  } catch (error) {
    console.error('Token verification failed:', error);
    return NextResponse.json({
      valid: false,
      user: null,
    });
  }
});
