import { describe, expect, it } from 'vitest'
import { HOME_WIDGET_IDS } from './layout'
import {
  homeLayoutKey,
  isSeedPhoneLayout,
  movePhoneWidget,
  phoneMoveBounds,
  phoneSize,
  resolvePhoneLayout,
  seedPhoneLayout,
  setPhoneWidgetSize,
} from './phone-layout'
import type { HomeLayoutEntry } from '@/lib/settings/schema'

const DESKTOP: HomeLayoutEntry[] = [
  { id: 'money', span: 3, hidden: false, height: 400 },
  { id: 'calendar', span: 1, hidden: false },
  { id: 'people', span: 2, hidden: true },
  { id: 'due-soon', span: 4, hidden: false },
]

const ids = (layout: HomeLayoutEntry[]) => layout.map((entry) => entry.id)

describe('seedPhoneLayout', () => {
  it('keeps the desktop order and hidden flags, with phone default sizes and no heights', () => {
    const seed = seedPhoneLayout(DESKTOP)
    expect(ids(seed).slice(0, 4)).toEqual(['money', 'calendar', 'people', 'due-soon'])
    expect(seed.slice(0, 4)).toEqual([
      { id: 'money', span: 1, hidden: false },
      { id: 'calendar', span: 2, hidden: false },
      { id: 'people', span: 1, hidden: true },
      { id: 'due-soon', span: 2, hidden: false },
    ])
  })

  it('covers every registered widget, keeping registry visibility for unsaved ones', () => {
    const seed = seedPhoneLayout(DESKTOP)
    expect(ids(seed).sort()).toEqual([...HOME_WIDGET_IDS].sort())
    expect(seed.find((entry) => entry.id === 'health')?.hidden).toBe(true)
  })

  it('works with no desktop layout saved', () => {
    const seed = seedPhoneLayout(null)
    expect(ids(seed)).toEqual([...HOME_WIDGET_IDS])
    expect(seed.find((entry) => entry.id === 'calendar')?.span).toBe(2)
    expect(seed.find((entry) => entry.id === 'money')?.span).toBe(1)
  })
})

describe('resolvePhoneLayout', () => {
  it('derives from the desktop layout until a phone layout is saved', () => {
    expect(resolvePhoneLayout(null, DESKTOP)).toEqual(seedPhoneLayout(DESKTOP))
    expect(resolvePhoneLayout(undefined, DESKTOP)).toEqual(seedPhoneLayout(DESKTOP))
  })

  it('a saved phone layout ignores the desktop one entirely', () => {
    const phone: HomeLayoutEntry[] = [
      { id: 'people', span: 2, hidden: false },
      { id: 'money', span: 1, hidden: true },
    ]
    const resolved = resolvePhoneLayout(phone, DESKTOP)
    expect(resolved.slice(0, 2)).toEqual(phone)
    // Unsaved widgets append in registry order with phone defaults.
    expect(resolved.find((entry) => entry.id === 'calendar')).toEqual({ id: 'calendar', span: 2, hidden: false })
    expect(resolved.find((entry) => entry.id === 'health')?.hidden).toBe(true)
  })

  it('clamps desktop-sized spans to wide and drops heights and unknown ids', () => {
    const resolved = resolvePhoneLayout(
      [{ id: 'money', span: 4, hidden: false, height: 300 }, { id: 'retired-widget', span: 1, hidden: false }],
      DESKTOP,
    )
    expect(resolved[0]).toEqual({ id: 'money', span: 2, hidden: false })
    expect(ids(resolved)).not.toContain('retired-widget')
  })

  it('an empty saved phone layout is still a saved layout', () => {
    const resolved = resolvePhoneLayout([], DESKTOP)
    expect(ids(resolved)).toEqual([...HOME_WIDGET_IDS])
  })
})

describe('phone edits', () => {
  const layout: HomeLayoutEntry[] = [
    { id: 'a', span: 1, hidden: false },
    { id: 'b', span: 1, hidden: true },
    { id: 'c', span: 2, hidden: false },
    { id: 'd', span: 1, hidden: false },
  ]

  it('moves among visible widgets, past hidden ones', () => {
    expect(ids(movePhoneWidget(layout, 'c', -1))).toEqual(['c', 'a', 'b', 'd'])
    expect(ids(movePhoneWidget(layout, 'a', 1))).toEqual(['b', 'c', 'a', 'd'])
    expect(ids(movePhoneWidget(layout, 'a', -1))).toEqual(['a', 'b', 'c', 'd'])
    expect(ids(movePhoneWidget(layout, 'd', 1))).toEqual(['a', 'b', 'c', 'd'])
  })

  it('reports move bounds', () => {
    expect(phoneMoveBounds(layout, 'a')).toEqual({ canMoveUp: false, canMoveDown: true })
    expect(phoneMoveBounds(layout, 'd')).toEqual({ canMoveUp: true, canMoveDown: false })
  })

  it('sets small and wide', () => {
    const wide = setPhoneWidgetSize(layout, 'a', 'wide')
    expect(phoneSize(wide[0])).toBe('wide')
    expect(phoneSize(setPhoneWidgetSize(wide, 'a', 'small')[0])).toBe('small')
    expect(wide[1]).toBe(layout[1])
  })

  it('knows when the layout is the seed', () => {
    const seed = seedPhoneLayout(DESKTOP)
    expect(isSeedPhoneLayout(seed, DESKTOP)).toBe(true)
    expect(isSeedPhoneLayout(setPhoneWidgetSize(seed, 'money', 'wide'), DESKTOP)).toBe(false)
  })

  it('each device type writes only its own column', () => {
    expect(homeLayoutKey(true)).toBe('home_layout_phone')
    expect(homeLayoutKey(false)).toBe('home_layout')
  })
})
