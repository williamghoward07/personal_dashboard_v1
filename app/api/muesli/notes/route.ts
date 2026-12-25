import { NextRequest, NextResponse } from 'next/server'
import { resolveMuesliCaller } from '@/lib/muesli/auth'
import { fetchTimetable, TimetableNotConfiguredError } from '@/lib/timetable/feed'

// Muesli publishes (PUT) or withdraws (DELETE) the notes of one recording.
// One row per (user, recording): publishing again replaces or moves it.
// Writes muesli_notes only, never prep state or tasks. The service-role
// client bypasses RLS, so every query here filters by or sets user_id.

const LIMITS = { recordingId: 200, sessionUid: 512, title: 500, notesMarkdown: 200_000 }

type Body = Record<keyof typeof LIMITS, string>

function isBody(value: unknown): value is Body {
  const body = value as Record<string, unknown> | null
  return Object.entries(LIMITS).every(([key, max]) => {
    const field = body?.[key]
    return typeof field === 'string' && !!field.trim() && field.length <= max
  })
}

const fail = (error: string, status: number) => NextResponse.json({ error }, { status })

export async function PUT(request: NextRequest) {
  const caller = resolveMuesliCaller(request)
  if (!caller) return fail('unauthorized', 401)

  const body: unknown = await request.json().catch(() => null)
  if (!isBody(body)) return fail('invalid_request', 400)

  // The session snapshot comes from the feed, never from the caller. A
  // session that has since left the feed keeps the snapshot already stored.
  let feedError: unknown = null
  const sessions = await fetchTimetable().catch((err: unknown) => {
    feedError = err
    return null
  })
  const session = sessions?.find((s) => s.uid === body.sessionUid)
  let snapshot = session && {
    module_code: session.moduleCode,
    session_title: session.title,
    starts_at: session.start,
  }
  if (!snapshot) {
    const { data, error } = await caller.supabase
      .from('muesli_notes')
      .select('module_code, session_title, starts_at')
      .eq('user_id', caller.userId)
      .eq('recording_id', body.recordingId)
      .eq('session_uid', body.sessionUid)
      .maybeSingle()
    if (error) {
      console.error('[muesli] snapshot lookup failed:', error.message)
      return fail('save_failed', 500)
    }
    if (!data) {
      if (sessions) return fail('unknown_session', 404)
      if (feedError instanceof TimetableNotConfiguredError) return fail('not_configured', 409)
      console.error('[muesli] timetable fetch failed:', feedError)
      return fail('timetable_fetch_failed', 502)
    }
    snapshot = data as NonNullable<typeof snapshot>
  }

  const { error } = await caller.supabase.from('muesli_notes').upsert(
    {
      user_id: caller.userId,
      recording_id: body.recordingId,
      session_uid: body.sessionUid,
      title: body.title,
      notes_markdown: body.notesMarkdown,
      updated_at: new Date().toISOString(),
      ...snapshot,
    },
    { onConflict: 'user_id,recording_id' }
  )
  if (error) {
    console.error('[muesli] save failed:', error.message)
    return fail('save_failed', 500)
  }
  return NextResponse.json({ ok: true })
}

export async function DELETE(request: NextRequest) {
  const caller = resolveMuesliCaller(request)
  if (!caller) return fail('unauthorized', 401)
  const recordingId = request.nextUrl.searchParams.get('recordingId')
  if (!recordingId) return fail('invalid_request', 400)

  const { error } = await caller.supabase
    .from('muesli_notes')
    .delete()
    .eq('user_id', caller.userId)
    .eq('recording_id', recordingId)
  if (error) {
    console.error('[muesli] delete failed:', error.message)
    return fail('delete_failed', 500)
  }
  return NextResponse.json({ ok: true })
}
