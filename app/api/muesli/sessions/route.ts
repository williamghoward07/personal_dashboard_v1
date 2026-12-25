import { NextRequest, NextResponse } from 'next/server'
import { resolveMuesliCaller } from '@/lib/muesli/auth'
import { fetchTimetable, TimetableNotConfiguredError } from '@/lib/timetable/feed'
import { sessionsInRange } from '@/lib/timetable/ics'

// Timetable sessions in [timeMin, timeMax) for Muesli to match a recording
// against. The feed only: no prep state and no database.
export async function GET(request: NextRequest) {
  if (!resolveMuesliCaller(request)) return NextResponse.json({ error: 'unauthorized' }, { status: 401 })

  const timeMin = request.nextUrl.searchParams.get('timeMin') ?? ''
  const timeMax = request.nextUrl.searchParams.get('timeMax') ?? ''
  // False for a missing or unparseable bound too (NaN compares false).
  if (!(Date.parse(timeMin) < Date.parse(timeMax))) {
    return NextResponse.json({ error: 'invalid_request' }, { status: 400 })
  }

  try {
    return NextResponse.json({ sessions: sessionsInRange(await fetchTimetable(), timeMin, timeMax) })
  } catch (err) {
    if (err instanceof TimetableNotConfiguredError) {
      return NextResponse.json({ error: 'not_configured' }, { status: 409 })
    }
    console.error('[muesli] timetable fetch failed:', err)
    return NextResponse.json({ error: 'timetable_fetch_failed' }, { status: 502 })
  }
}
