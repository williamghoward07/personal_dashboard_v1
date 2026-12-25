// @vitest-environment node
import { readFileSync } from 'node:fs'
import { createServerClient } from '@supabase/ssr'
import { describe, expect, it, vi } from 'vitest'

// The iPhone app sends its own Supabase session to this site's API routes in
// the cookie format @supabase/ssr reads. The Swift tests (StudyKit's
// AuthTests) check that the app writes exactly these cookies; this checks
// that the library, at the version the site runs, still accepts them.
const fixture = JSON.parse(
  readFileSync('ios/StudyKit/Tests/StudyKitTests/Fixtures/session-cookies.json', 'utf8')
) as Record<string, { accessTokenLength: number; cookies: { name: string; value: string }[] }>

describe.each(Object.entries(fixture))('app session cookie (%s)', (_name, { accessTokenLength, cookies }) => {
  it('is accepted by the site without being refreshed', async () => {
    const setAll = vi.fn()
    const fetchMock = vi.fn(async (..._args: Parameters<typeof fetch>) =>
      Response.json({ id: '00000000-0000-4000-8000-000000000001', aud: 'authenticated' })
    )
    const supabase = createServerClient('https://abcdefghijklmnopqrst.supabase.co', 'key', {
      cookies: { getAll: () => cookies, setAll },
      global: { fetch: fetchMock },
    })

    const { data, error } = await supabase.auth.getUser()

    expect(error).toBeNull()
    expect(data.user?.id).toBe('00000000-0000-4000-8000-000000000001')
    expect(fetchMock).toHaveBeenCalledTimes(1) // only /user: never a token refresh
    const [url, init] = fetchMock.mock.calls[0]
    expect(String(url)).toContain('/auth/v1/user')
    expect(new Headers(init?.headers).get('authorization')).toBe(`Bearer ${'a'.repeat(accessTokenLength)}`)
    expect(setAll).not.toHaveBeenCalled()
  })
})
