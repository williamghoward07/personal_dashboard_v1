// The phone Home layout: a 2-column grid where each widget is half width
// (a one-fact "small" card that expands on tap) or full width. Kept apart
// from the desktop layout so arranging one device type never moves the
// other: `user_settings.home_layout` is desktop, `home_layout_phone` is
// phone. React-free like lib/home/layout.ts.
//
// Spans reuse HomeLayoutEntry: 1 = small (half width), 2 = wide. Heights
// are a desktop-only concept and are dropped here.

import { mergeHomeLayout, type HomeLayoutEntry, type HomeWidgetSpan } from '@/lib/settings/schema'
import { HOME_WIDGET_IDS, homeWidgetMeta, reorderLayout, resolveHomeLayout } from './layout'

/** Viewports narrower than this (CSS px) get the phone layout. Matches Tailwind's `md`. */
export const PHONE_MAX_WIDTH = 767
export const PHONE_MEDIA_QUERY = `(max-width: ${PHONE_MAX_WIDTH}px)`

export type PhoneWidgetSize = 'small' | 'wide'

/** Long lists read badly at half width, so these start full width. */
export const PHONE_WIDE_BY_DEFAULT: ReadonlySet<string> = new Set(['calendar', 'due-soon'])

export function phoneSize(entry: Pick<HomeLayoutEntry, 'span'>): PhoneWidgetSize {
  return entry.span >= 2 ? 'wide' : 'small'
}

function spanFor(size: PhoneWidgetSize): HomeWidgetSpan {
  return size === 'wide' ? 2 : 1
}

function defaultPhoneSpan(id: string): HomeWidgetSpan {
  return PHONE_WIDE_BY_DEFAULT.has(id) ? 2 : 1
}

/**
 * A first phone layout from the desktop one: same order and hidden flags,
 * phone default sizes. `desktopStored` is the raw saved `home_layout`.
 */
export function seedPhoneLayout(desktopStored: readonly HomeLayoutEntry[] | null | undefined): HomeLayoutEntry[] {
  return resolveHomeLayout(desktopStored).map((entry) => ({
    id: entry.id,
    span: defaultPhoneSpan(entry.id),
    hidden: entry.hidden,
  }))
}

/**
 * The phone layout to render. With no saved phone layout (`null`), it is
 * derived from the desktop one; nothing is written until the user arranges
 * Home on a phone. A saved phone layout keeps its own order, sizes and
 * hidden flags; widgets added to the code since take their registry
 * visibility and phone default size.
 */
export function resolvePhoneLayout(
  phoneStored: readonly HomeLayoutEntry[] | null | undefined,
  desktopStored: readonly HomeLayoutEntry[] | null | undefined,
): HomeLayoutEntry[] {
  if (!Array.isArray(phoneStored)) return seedPhoneLayout(desktopStored)

  const storedIds = new Set(phoneStored.map((entry) => entry?.id))
  return mergeHomeLayout(phoneStored, HOME_WIDGET_IDS).map((entry) => {
    if (!storedIds.has(entry.id)) {
      const meta = homeWidgetMeta(entry.id)
      return { id: entry.id, span: defaultPhoneSpan(entry.id), hidden: meta?.defaultHidden ?? false }
    }
    return { id: entry.id, span: entry.span >= 2 ? 2 : 1, hidden: entry.hidden }
  })
}

export function setPhoneWidgetSize(layout: readonly HomeLayoutEntry[], id: string, size: PhoneWidgetSize): HomeLayoutEntry[] {
  return layout.map((entry) => (entry.id === id ? { ...entry, span: spanFor(size) } : entry))
}

/**
 * Moves a widget one place earlier (-1) or later (+1) among the *visible*
 * widgets, so a tap always visibly moves it. Hidden widgets keep their
 * relative order. At either end it is a no-op.
 */
export function movePhoneWidget(layout: readonly HomeLayoutEntry[], id: string, direction: -1 | 1): HomeLayoutEntry[] {
  const visible = layout.filter((entry) => !entry.hidden)
  const index = visible.findIndex((entry) => entry.id === id)
  const neighbour = index === -1 ? undefined : visible[index + direction]
  if (!neighbour) return layout.slice()
  return reorderLayout(layout, id, neighbour.id)
}

/** Whether `id` can move earlier / later among the visible widgets. */
export function phoneMoveBounds(layout: readonly HomeLayoutEntry[], id: string) {
  const visible = layout.filter((entry) => !entry.hidden)
  const index = visible.findIndex((entry) => entry.id === id)
  return { canMoveUp: index > 0, canMoveDown: index !== -1 && index < visible.length - 1 }
}

/** True when the phone layout is exactly what `seedPhoneLayout` would give (disables "Reset"). */
export function isSeedPhoneLayout(
  layout: readonly HomeLayoutEntry[],
  desktopStored: readonly HomeLayoutEntry[] | null | undefined,
): boolean {
  const seed = seedPhoneLayout(desktopStored)
  return seed.length === layout.length && seed.every((expected, index) => {
    const actual = layout[index]
    return actual.id === expected.id && actual.span === expected.span && actual.hidden === expected.hidden
  })
}

/** Which `user_settings` column a device type reads and writes. */
export function homeLayoutKey(isPhone: boolean): 'home_layout' | 'home_layout_phone' {
  return isPhone ? 'home_layout_phone' : 'home_layout'
}
