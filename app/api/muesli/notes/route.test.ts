// @vitest-environment node
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'

vi.mock('server-only', () => ({}))
const createAdminClient = vi.fn()
vi.mock('@/lib/supabase/admin', () => ({ createAdminClient: () => createAdminClient() }))
const fetchTimetable = vi.fn()
vi.mock('@/lib/timetable/feed', () => ({
  fetchTimetable: () => fetchTimetable(),
  TimetableNotConfiguredError: class extends Error {},
}))

import { TimetableNotConfiguredError } from '@/lib/timetable/feed'
import { DELETE, PUT } from './route'

type Result = { data?: unknown; error?: { message: string } | null }

/** Records every table, filter and write, so owner scoping can be asserted. */
function fakeSupabase(results: { select?: Result; upsert?: Result; delete?: Result } = {}) {
  const calls: unknown[][] = []
  const supabase = {
    from(table: string) {
      calls.push(['from', table])
      let op: 'select' | 'delete' = 'select'
      const builder = {
        select: (columns: string) => (calls.push(['select', columns]), builder),
        delete: () => ((op = 'delete'), calls.push(['delete']), builder),
        eq: (column: string, value: string) => (calls.push(['eq', column, value]), builder),
        maybeSingle: async () => ({ data: null, error: null, ...results.select }),
        upsert: async (row: unknown, options: unknown) => {
          calls.push(['upsert', row, options])
          return { error: null, ...results.upsert }
        },
        then: (resolve: (v: Result) => unknown) => resolve({ error: null, ...results[op] }),
      }
      return builder
    },
  }
  createAdminClient.mockReturnValue(supabase)
  return { calls, upserted: () => calls.find((c) => c[0] === 'upsert') }
}

const feedSession = {
  uid: 'a@b.c#2026',
  title: 'ABCD1234: Example - Lecture',
  moduleCode: 'ABCD1234',
  moduleName: 'Example',
  type: 'Lecture',
  start: '2026-11-02T09:00:00.000Z',
  end: null,
  location: null,
}
const notes = { recordingId: 'rec-1', sessionUid: feedSession.uid, title: 'Week 5', notesMarkdown: '# Notes' }

const headers = (auth: string | null) => (auth ? { authorization: auth } : undefined)
const put = (body: unknown, auth: string | null = 'Bearer secret') =>
  PUT(
    new NextRequest('http://x/api/muesli/notes', {
      method: 'PUT',
      headers: headers(auth),
      body: typeof body === 'string' ? body : JSON.stringify(body),
    })
  )
const remove = (query: string, auth: string | null = 'Bearer secret') =>
  DELETE(new NextRequest(`http://x/api/muesli/notes${query}`, { method: 'DELETE', headers: headers(auth) }))
const outcome = async (res: Response) => [res.status, await res.json()]

beforeEach(() => {
  vi.stubEnv('MUESLI_API_TOKEN', 'secret')
  vi.stubEnv('MUESLI_OWNER_USER_ID', 'owner-1')
  createAdminClient.mockReset()
  fetchTimetable.mockReset().mockResolvedValue([feedSession])
  vi.spyOn(console, 'error').mockImplementation(() => {})
})
afterEach(() => {
  vi.unstubAllEnvs()
  vi.restoreAllMocks()
})

describe('authorisation', () => {
  it.each([null, 'Bearer wrong', 'Basic secret'])('refuses %j on PUT and DELETE before touching the database', async (auth) => {
    expect(await outcome(await put(notes, auth))).toEqual([401, { error: 'unauthorized' }])
    expect(await outcome(await remove('?recordingId=rec-1', auth))).toEqual([401, { error: 'unauthorized' }])
    expect(createAdminClient).not.toHaveBeenCalled()
  })

  it('does not accept another integration’s token', async () => {
    vi.stubEnv('TIMER_API_TOKEN', 'timer')
    vi.stubEnv('BLACKBOARD_SYNC_TOKEN', 'blackboard')
    expect((await put(notes, 'Bearer timer')).status).toBe(401)
    expect((await put(notes, 'Bearer blackboard')).status).toBe(401)
  })

  it.each(['MUESLI_API_TOKEN', 'MUESLI_OWNER_USER_ID'])('is disabled when %s is unset', async (name) => {
    vi.stubEnv(name, '')
    expect((await put(notes)).status).toBe(401)
    expect((await remove('?recordingId=rec-1')).status).toBe(401)
  })
})

describe('PUT /api/muesli/notes', () => {
  it('upserts one row per owner and recording, with the snapshot from the feed', async () => {
    const db = fakeSupabase()
    // Fields a caller might try to smuggle in are ignored.
    const res = await put({ ...notes, user_id: 'intruder', module_code: 'FAKE', session_title: 'Fake', transcript: 'words' })
    expect(await outcome(res)).toEqual([200, { ok: true }])
    const [, row, options] = db.upserted()!
    expect(row).toEqual({
      user_id: 'owner-1',
      recording_id: 'rec-1',
      session_uid: feedSession.uid,
      title: 'Week 5',
      notes_markdown: '# Notes',
      updated_at: expect.any(String),
      module_code: 'ABCD1234',
      session_title: feedSession.title,
      starts_at: feedSession.start,
    })
    expect(options).toEqual({ onConflict: 'user_id,recording_id' })
    expect(db.calls.filter((c) => c[0] === 'from')).toEqual([['from', 'muesli_notes']])
  })

  it.each([
    ['not JSON', 'nope'],
    ['null', null],
    ['a missing field', { ...notes, title: undefined }],
    ['a blank field', { ...notes, notesMarkdown: '  ' }],
    ['a non-string', { ...notes, recordingId: 7 }],
    ['a long title', { ...notes, title: 'x'.repeat(501) }],
    ['long notes', { ...notes, notesMarkdown: 'x'.repeat(200_001) }],
  ])('rejects %s', async (_name, body) => {
    const db = fakeSupabase()
    expect(await outcome(await put(body))).toEqual([400, { error: 'invalid_request' }])
    expect(db.calls).toEqual([])
  })

  it('keeps the stored snapshot for a session that has left the feed', async () => {
    const stored = { module_code: 'ABCD1234', session_title: 'Old title', starts_at: '2026-10-01T09:00:00+00:00' }
    const db = fakeSupabase({ select: { data: stored } })
    fetchTimetable.mockResolvedValue([])
    expect((await put(notes)).status).toBe(200)
    expect(db.calls.filter((c) => c[0] === 'eq')).toEqual([
      ['eq', 'user_id', 'owner-1'],
      ['eq', 'recording_id', 'rec-1'],
      ['eq', 'session_uid', feedSession.uid],
    ])
    expect(db.upserted()![1]).toMatchObject({ ...stored, user_id: 'owner-1' })
  })

  it.each([
    ['an unknown session', () => fetchTimetable.mockResolvedValue([]), 404, 'unknown_session'],
    ['a failing feed', () => fetchTimetable.mockRejectedValue(new Error('down')), 502, 'timetable_fetch_failed'],
    ['no feed configured', () => fetchTimetable.mockRejectedValue(new TimetableNotConfiguredError()), 409, 'not_configured'],
  ])('writes nothing for %s with no stored row', async (_name, arrange, status, error) => {
    const db = fakeSupabase()
    arrange()
    expect(await outcome(await put(notes))).toEqual([status, { error }])
    expect(db.upserted()).toBeUndefined()
  })

  it('reports a database failure without writing', async () => {
    const db = fakeSupabase({ select: { error: { message: 'boom' } } })
    fetchTimetable.mockResolvedValue([])
    expect(await outcome(await put(notes))).toEqual([500, { error: 'save_failed' }])
    expect(db.upserted()).toBeUndefined()

    fakeSupabase({ upsert: { error: { message: 'boom' } } })
    fetchTimetable.mockResolvedValue([feedSession])
    expect(await outcome(await put(notes))).toEqual([500, { error: 'save_failed' }])
  })
})

describe('DELETE /api/muesli/notes', () => {
  it('deletes only the owner’s row for that recording', async () => {
    const db = fakeSupabase()
    expect(await outcome(await remove('?recordingId=rec%201'))).toEqual([200, { ok: true }])
    expect(db.calls).toEqual([
      ['from', 'muesli_notes'],
      ['delete'],
      ['eq', 'user_id', 'owner-1'],
      ['eq', 'recording_id', 'rec 1'],
    ])
  })

  it('needs a recording id', async () => {
    const db = fakeSupabase()
    expect(await outcome(await remove(''))).toEqual([400, { error: 'invalid_request' }])
    expect(await outcome(await remove('?recordingId='))).toEqual([400, { error: 'invalid_request' }])
    expect(db.calls).toEqual([])
  })

  it('reports a database failure', async () => {
    fakeSupabase({ delete: { error: { message: 'boom' } } })
    expect(await outcome(await remove('?recordingId=rec-1'))).toEqual([500, { error: 'delete_failed' }])
  })
})
