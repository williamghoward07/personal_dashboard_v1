import { createServerClient } from '@supabase/ssr'
import { type NextRequest, NextResponse } from 'next/server'

// /api/alexa has no Supabase session (Alexa calls it); it verifies Amazon's
// signature itself — see lib/alexa/verify.ts.
// /api/timer is also called by the Mac/Shortcuts with a bearer token and no
// session; every route checks the caller itself (lib/timer/auth.ts).
// /api/cron is called by Vercel with CRON_SECRET; each route checks it.
// /api/blackboard is called by the Chrome extension with its own bearer
// token and no session (lib/blackboard/auth.ts).
// /api/muesli is called by the Muesli server with its own bearer token and no
// session; every route checks the token itself (lib/muesli/auth.ts).
const PUBLIC_PATHS = ['/login', '/auth', '/api/alexa', '/api/timer', '/api/cron', '/api/blackboard', '/api/muesli']

function isPublicPath(pathname: string) {
  return PUBLIC_PATHS.some((path) => pathname === path || pathname.startsWith(`${path}/`))
}

export async function proxy(request: NextRequest) {
  let supabaseResponse = NextResponse.next({ request })

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll()
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value }) => request.cookies.set(name, value))
          supabaseResponse = NextResponse.next({ request })
          cookiesToSet.forEach(({ name, value, options }) =>
            supabaseResponse.cookies.set(name, value, options)
          )
        },
      },
    }
  )

  // Do not run any logic between createServerClient and getUser() — it
  // refreshes the session token and must run on every request.
  const {
    data: { user },
  } = await supabase.auth.getUser()

  if (!user && !isPublicPath(request.nextUrl.pathname)) {
    const url = request.nextUrl.clone()
    url.pathname = '/login'
    return NextResponse.redirect(url)
  }

  return supabaseResponse
}

export const config = {
  matcher: [
    '/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)',
  ],
}
