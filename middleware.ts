import { getToken } from 'next-auth/jwt'
import { NextRequest, NextResponse } from 'next/server'

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl

  // Skip auth entirely for these paths
  if (
    pathname.startsWith('/api/auth') ||
    pathname.startsWith('/api/cron') ||   // Cron routes do their own secret-key auth
    pathname.startsWith('/api/health') ||
    pathname.startsWith('/_next') ||
    pathname === '/favicon.ico' ||
    pathname === '/logo.png'
  ) {
    return NextResponse.next()
  }

  try {
    const token = await getToken({
      req: request,
      secret: process.env.NEXTAUTH_SECRET,
    })

    if (!token) {
      if (pathname.startsWith('/api/')) {
        return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
      }
      const url = new URL('/api/auth/signin', request.url)
      url.searchParams.set('callbackUrl', pathname)
      return NextResponse.redirect(url)
    }
  } catch {
    return NextResponse.next()
  }

  // Mobile auto-redirect: authenticated user hitting / on mobile -> /mobile.
  // ?desktop=1 bypasses (used by the "Desktop site" link on /mobile).
  if (pathname === '/') {
    const ua = request.headers.get('user-agent') ?? ''
    const isMobile = /Android|iPhone|iPad|iPod|webOS|BlackBerry|IEMobile|Opera Mini/i.test(ua)
    const wantsDesktop = request.nextUrl.searchParams.get('desktop') === '1'
    if (isMobile && !wantsDesktop) {
      return NextResponse.redirect(new URL('/mobile', request.url))
    }
  }

  return NextResponse.next()
}

export const config = {
  matcher: [
    '/((?!api/auth|_next/static|_next/image|favicon.ico|logo.png).*)',
  ],
}
