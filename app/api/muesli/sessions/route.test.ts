// @vitest-environment node
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'

vi.mock('server-only', () => ({}))
vi.mock('@/lib/supabase/admin', () => ({ createAdminClient: () => ({}) }))
const fetchTimetable = vi.fn()
vi.mock('@/lib/timetable/feed', () => ({
  fetchTimetable: () => fetchTimetable(),
  TimetableNotConfiguredError: class extends Error {},
}))

import { TimetableNotConfiguredError } from '@/lib/timetable/feed'
import { GET } from './route'

const session = (uid: string, start: string) => ({
  uid,
  title: 'ABCD1234: Example - Lecture',
  moduleCode: 'ABCD1234',
  moduleName: 'Example',
  type: 'Lecture',
  start,
  end: null,
  location: null,
})
const inside = session('in@x', '2026-11-02T09:00:00.000Z')
const outside = session('out@x', '2026-11-09T09:00:00.000Z')

const get = (query: string, auth: string | null = 'Bearer secret') =>
  GET(new NextRequest(`http://x/api/muesli/sessions${query}`, { headers: auth ? { authorization: auth } : {} }))
const DAY = '?timeMin=2026-11-02T00:00:00Z&timeMax=2026-11-03T00:00:00Z'

beforeEach(() => {
  vi.stubEnv('MUESLI_API_TOKEN', 'secret')
  vi.stubEnv('MUESLI_OWNER_USER_ID', 'owner-1')
  fetchTimetable.mockReset().mockResolvedValue([inside, outside])
  vi.spyOn(console, 'error').mockImplementation(() => {})
})
afterEach(() => {
  vi.unstubAllEnvs()
  vi.restoreAllMocks()
})

describe('GET /api/muesli/sessions', () => {
  it('refuses a missing or wrong token without reading the feed', async () => {
    for (const auth of [null, 'Bearer wrong', 'secret']) {
      const res = await get(DAY, auth)
      expect(res.status).toBe(401)
      expect(await res.json()).toEqual({ error: 'unauthorized' })
    }
    expect(fetchTimetable).not.toHaveBeenCalled()
  })

  it.each(['MUESLI_API_TOKEN', 'MUESLI_OWNER_USER_ID'])('is disabled when %s is unset', async (name) => {
    vi.stubEnv(name, '')
    expect((await get(DAY)).status).toBe(401)
  })

  it('returns only the sessions in range', async () => {
    const res = await get(DAY)
    expect(res.status).toBe(200)
    expect(await res.json()).toEqual({ sessions: [inside] })
  })

  it.each([
    '',
    '?timeMin=2026-11-02T00:00:00Z',
    '?timeMin=nope&timeMax=2026-11-03T00:00:00Z',
    '?timeMin=2026-11-03T00:00:00Z&timeMax=2026-11-02T00:00:00Z',
  ])('rejects the range %j', async (query) => {
    const res = await get(query)
    expect(res.status).toBe(400)
    expect(await res.json()).toEqual({ error: 'invalid_request' })
  })

  it('says when the feed is not configured or failing', async () => {
    fetchTimetable.mockRejectedValueOnce(new TimetableNotConfiguredError())
    const unset = await get(DAY)
    expect([unset.status, await unset.json()]).toEqual([409, { error: 'not_configured' }])

    fetchTimetable.mockRejectedValueOnce(new Error('down'))
    const down = await get(DAY)
    expect([down.status, await down.json()]).toEqual([502, { error: 'timetable_fetch_failed' }])
  })
})
