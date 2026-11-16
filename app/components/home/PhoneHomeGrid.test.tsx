import { act, cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'
import type { HomeLayoutEntry } from '@/lib/home/layout'
import { resolvePhoneLayout, setPhoneWidgetSize } from '@/lib/home/phone-layout'
import HomeGrid from './HomeGrid'

const { updateSettings, settings } = vi.hoisted(() => ({
  updateSettings: vi.fn(async () => {}),
  settings: {
    home_layout: [] as HomeLayoutEntry[],
    home_layout_phone: null as HomeLayoutEntry[] | null,
  },
}))

vi.mock('../settings/SettingsProvider', () => ({
  useAppSettings: () => ({ settings, updateSettings }),
}))

vi.mock('./widget-registry', () => {
  const Widget = ({ compact }: { compact?: boolean }) => <p>{compact ? 'compact' : 'full'}</p>
  return { homeWidgetComponent: () => Widget }
})

function stubViewport(phone: boolean) {
  vi.stubGlobal('matchMedia', (query: string) => ({
    matches: phone && query.includes('max-width'),
    addEventListener() {},
    removeEventListener() {},
  }))
  vi.stubGlobal('ResizeObserver', class {
    observe() {}
    disconnect() {}
  })
}

beforeEach(() => {
  settings.home_layout = [
    { id: 'money', span: 3, hidden: false },
    { id: 'calendar', span: 1, hidden: false },
    { id: 'due-soon', span: 2, hidden: false },
  ]
  settings.home_layout_phone = null
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
  updateSettings.mockClear()
})

it('on a phone, seeds from the desktop order with small cards and wide Calendar/Study priorities', () => {
  stubViewport(true)
  render(<HomeGrid heading={<h1>Home</h1>} query={null} />)
  const cells = [...document.querySelectorAll('[data-home-widget]')]
  expect(cells.slice(0, 3).map((cell) => cell.getAttribute('data-home-widget'))).toEqual(['money', 'calendar', 'due-soon'])
  expect(cells[0].className).toContain('col-span-1')
  expect(cells[1].className).toContain('col-span-2')
  expect(screen.getByRole('button', { name: 'Open Money' })).toBeTruthy()
  expect(screen.queryByRole('button', { name: 'Open Calendar' })).toBeNull()
  expect(updateSettings).not.toHaveBeenCalled()
})

it('customising on a phone writes only the phone layout', async () => {
  stubViewport(true)
  render(<HomeGrid heading={<h1>Home</h1>} query={null} />)
  fireEvent.click(screen.getByRole('button', { name: 'Customise' }))
  await act(async () => { fireEvent.click(screen.getByRole('button', { name: 'Money: Wide' })) })
  const expected = setPhoneWidgetSize(resolvePhoneLayout(null, settings.home_layout), 'money', 'wide')
  expect(updateSettings).toHaveBeenCalledExactlyOnceWith({ home_layout_phone: expected })
})

it('a saved phone layout wins over the desktop one', () => {
  stubViewport(true)
  settings.home_layout_phone = [{ id: 'due-soon', span: 1, hidden: false }, { id: 'money', span: 2, hidden: true }]
  render(<HomeGrid heading={<h1>Home</h1>} query={null} />)
  expect(document.querySelector('[data-home-widget]')?.getAttribute('data-home-widget')).toBe('due-soon')
  expect(document.querySelector('[data-home-widget="money"]')).toBeNull()
  expect(screen.getByRole('button', { name: 'Open Study priorities' })).toBeTruthy()
})

it('on a desktop, renders the desktop grid and no phone cards', () => {
  stubViewport(false)
  render(<HomeGrid heading={<h1>Home</h1>} query={null} />)
  expect(screen.queryByRole('button', { name: /^Open / })).toBeNull()
  expect(document.querySelectorAll('[data-home-widget]').length).toBeGreaterThan(0)
})
