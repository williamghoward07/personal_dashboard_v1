// @vitest-environment node
import { describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'

// A signed-out caller: no Supabase user.
vi.mock('@supabase/ssr', () => ({
  createServerClient: () => ({ auth: { getUser: async () => ({ data: { user: null } }) } }),
}))

import { proxy } from './proxy'

const visit = (path: string) => proxy(new NextRequest(`http://x${path}`))

describe('proxy, signed out', () => {
  it.each(['/api/muesli/sessions', '/api/muesli/notes'])('lets %s through to check its own token', async (path) => {
    const res = await visit(path)
    expect(res.status).toBe(200)
    expect(res.headers.get('location')).toBeNull()
  })

  it.each(['/lectures/session?uid=a', '/api/timetable', '/api/mueslix'])('still sends %s to /login', async (path) => {
    const res = await visit(path)
    expect(res.status).toBe(307)
    expect(new URL(res.headers.get('location')!).pathname).toBe('/login')
  })
})
