import 'server-only'
import type { SupabaseClient } from '@supabase/supabase-js'
import { createAdminClient } from '@/lib/supabase/admin'
import { bearerToken, tokensMatch } from '@/lib/timer/token'

// Who is calling a /api/muesli/* route: only the Muesli server, which sends
// `Authorization: Bearer $MUESLI_API_TOKEN`. It has no dashboard session, so
// it gets the service-role client and acts as MUESLI_OWNER_USER_ID. That
// client bypasses RLS: every query must filter by or set user_id.
//
// Same shape as lib/blackboard/auth.ts, with its own token so leaking one
// doesn't open the others. /api/muesli is public in proxy.ts because the
// routes check the caller here.

export interface MuesliCaller {
  supabase: SupabaseClient
  userId: string
}

export function resolveMuesliCaller(request: Request): MuesliCaller | null {
  const token = bearerToken(request.headers.get('authorization'))
  const expected = process.env.MUESLI_API_TOKEN
  const ownerId = process.env.MUESLI_OWNER_USER_ID
  // Unset env vars disable the routes entirely.
  if (!token || !expected || !ownerId || !tokensMatch(token, expected)) return null
  return { supabase: createAdminClient(), userId: ownerId }
}
