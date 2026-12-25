import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, cleanup, render, screen } from '@testing-library/react'
import SessionAssignmentView from './SessionAssignmentView'

// The "From Muesli" section of the session page. Everything else on the page
// is stubbed; only the Muesli query reaches the fake client.

const query = vi.hoisted(() => ({ calls: [] as unknown[][], result: vi.fn() }))
vi.mock('@/lib/supabase', () => ({
  supabase: {
    from(table: string) {
      query.calls.push(['from', table])
      const builder = {
        select: (columns: string) => (query.calls.push(['select', columns]), builder),
        eq: (column: string, value: string) => (query.calls.push(['eq', column, value]), builder),
        order: (column: string, options: unknown) => (query.calls.push(['order', column, options]), builder),
        then: (resolve: (v: unknown) => unknown) => Promise.resolve(query.result()).then(resolve),
      }
      return builder
    },
  },
}))

const saveState = vi.fn()
const addTask = vi.fn()
vi.mock('@/lib/lectures/use-timetable', () => ({
  useTimetable: () => ({
    loading: false,
    error: null,
    sessions: [
      {
        uid: 'a@b',
        title: 'Example - Lecture',
        moduleCode: null,
        moduleName: 'Example',
        type: 'Lecture',
        start: '2026-11-02T09:00:00.000Z',
        end: null,
        location: null,
        note: null,
        prepDone: false,
        notesDone: false,
        workspaceId: null,
      },
    ],
  }),
}))
vi.mock('@/lib/lectures/use-session-prep', () => ({
  useSessionPrep: () => ({ loading: false, state: null, readings: [], error: null, saveState }),
}))
vi.mock('@/lib/lectures/use-session-tasks', () => ({
  useSessionTasks: () => ({ loading: false, tasks: [], error: null, addTask }),
}))

beforeEach(() => {
  query.calls.length = 0
  query.result.mockReset()
  saveState.mockReset()
  addTask.mockReset()
})
afterEach(cleanup)

const note = (id: string, title: string, markdown: string) => ({
  id,
  title,
  notes_markdown: markdown,
  updated_at: '2026-11-02T12:00:00.000Z',
})

async function renderLoaded(result: { data: unknown; error: { code?: string; message: string } | null }) {
  query.result.mockReturnValue(result)
  // act flushes the query and the state update, so "hidden" isn't just "not loaded yet".
  const view = await act(async () => render(<SessionAssignmentView uid="a@b" />))
  expect(query.result).toHaveBeenCalled()
  return view
}

describe('From Muesli', () => {
  it('lists this session’s notes newest first, as read-only plain text', async () => {
    const markdown = '# Heading\n\n<img src=x onerror="alert(1)"> **bold**'
    const { container } = await renderLoaded({
      data: [note('2', 'Newer recording', markdown), note('1', 'Older recording', 'Plain')],
      error: null,
    })

    expect(screen.getByRole('heading', { name: 'From Muesli' })).toBeTruthy()
    expect(query.calls).toEqual([
      ['from', 'muesli_notes'],
      ['select', 'id, title, notes_markdown, updated_at'],
      ['eq', 'session_uid', 'a@b'],
      ['order', 'updated_at', { ascending: false }],
    ])
    const body = screen.getByRole('region', { name: 'Muesli notes: Newer recording' })
    // Line breaks kept, nothing parsed.
    expect(body.textContent).toBe(markdown)
    expect(body.className).toContain('whitespace-pre-wrap')
    expect(container.querySelector('img')).toBeNull()
    expect(screen.getAllByRole('heading', { level: 3 }).map((h) => h.textContent)).toEqual([
      'Newer recording',
      'Older recording',
    ])
    expect(saveState).not.toHaveBeenCalled()
    expect(addTask).not.toHaveBeenCalled()
  })

  it.each([
    ['there are no notes', { data: [], error: null }],
    ['the table is missing', { data: null, error: { code: 'PGRST205', message: 'not in the schema cache' } }],
  ])('is hidden when %s', async (_name, result) => {
    await renderLoaded(result)
    expect(screen.queryByRole('heading', { name: 'From Muesli' })).toBeNull()
    expect(screen.queryByRole('alert')).toBeNull()
  })

  it('says so when the notes could not be loaded', async () => {
    await renderLoaded({ data: null, error: { code: '42501', message: 'permission denied' } })
    expect(screen.getByRole('alert').textContent).toContain('Couldn’t load Muesli notes: permission denied')
  })
})
