// The one key fact a half-width phone Home card shows (CompactWidget),
// derived from data each widget has already loaded. Pure and Europe/London
// throughout, so every phrasing rule is testable.

import { addDays, daysBetween } from '@/lib/blackboard/dates'
import { londonDateKey } from '@/lib/google/london-day'

const TZ = 'Europe/London'

export type CompactTone = 'default' | 'muted' | 'alert'

export interface CompactFact {
  value: string | null
  detail: string | null
  tone: CompactTone
}

export function fact(value: string | null, detail: string | null = null, tone: CompactTone = 'default'): CompactFact {
  return { value, detail, tone }
}

/** A muted placeholder for loading / empty / error states. */
export function quietFact(detail: string): CompactFact {
  return fact(null, detail, 'muted')
}

/** "1 follow-up", "3 follow-ups". */
export function countLabel(n: number, singular: string, plural = `${singular}s`): string {
  return `${n} ${n === 1 ? singular : plural}`
}

/** "Mon 19 Oct" for a London day key. */
export function shortDay(dateKey: string): string {
  return new Date(`${dateKey}T12:00:00Z`).toLocaleDateString('en-GB', {
    timeZone: TZ,
    weekday: 'short',
    day: 'numeric',
    month: 'short',
  })
}

/** "14:05" on the London wall clock. */
export function clockTime(iso: string): string {
  return new Date(iso).toLocaleTimeString('en-GB', { timeZone: TZ, hour: '2-digit', minute: '2-digit' })
}

/** "Today", "Tomorrow", "In 3 days", "2 days overdue" — short enough for a 20px value. */
export function dueValue(dueOn: string, today: string): string {
  const days = daysBetween(today, dueOn)
  if (days === 0) return 'Today'
  if (days === 1) return 'Tomorrow'
  if (days > 1) return `In ${days} days`
  return days === -1 ? '1 day overdue' : `${-days} days overdue`
}

interface Dated {
  title: string
  dueOn: string | null
}

/** The next dated thing: when it's due as the value, its title as the detail. */
export function nextDueFact(items: readonly Dated[], today: string, empty: string): CompactFact {
  const next = items.find((item) => item.dueOn)
  if (!next?.dueOn) return quietFact(empty)
  return fact(dueValue(next.dueOn, today), next.title, daysBetween(today, next.dueOn) < 0 ? 'alert' : 'default')
}

/** Study priorities: overdue deadlines win; otherwise the next deadline. */
export function studyPriorityFact(
  { deadlines, overdue, prep }: { deadlines: readonly Dated[]; overdue: readonly Dated[]; prep: readonly Dated[] },
  today: string,
): CompactFact {
  if (overdue.length > 0) return fact(`${overdue.length} overdue`, overdue[0].title, 'alert')
  if (deadlines.some((item) => item.dueOn)) return nextDueFact(deadlines, today, '')
  if (prep.some((item) => item.dueOn)) {
    const next = nextDueFact(prep, today, '')
    return { ...next, detail: `Prep: ${next.detail}` }
  }
  return quietFact('No deadlines or prep')
}

export interface AgendaEntry {
  title: string
  /** ISO start for timed items; null for all-day items, tasks and deadlines. */
  start: string | null
}

/**
 * Calendar: the next thing on, from agenda days ([dateKey, items], any
 * order). Today's timed items that have already started are skipped.
 */
export function nextAgendaFact(days: readonly (readonly [string, readonly AgendaEntry[]])[], now: Date): CompactFact {
  const today = londonDateKey(now.toISOString())
  const tomorrow = addDays(today, 1)
  const sorted = [...days].filter(([date]) => date >= today).sort(([a], [b]) => a.localeCompare(b))
  for (const [date, items] of sorted) {
    const upcoming = items
      .filter((item) => date !== today || !item.start || Date.parse(item.start) >= now.getTime())
      // Timed items in start order; untimed (all-day) ones after them.
      .sort((a, b) => (a.start && b.start ? a.start.localeCompare(b.start) : a.start ? -1 : b.start ? 1 : 0))
    const next = upcoming[0]
    if (!next) continue
    if (date === today) return fact(next.start ? clockTime(next.start) : 'Today', next.title)
    const day = date === tomorrow ? 'Tomorrow' : shortDay(date)
    return fact(day, next.start ? `${clockTime(next.start)} · ${next.title}` : next.title)
  }
  return quietFact('Nothing scheduled')
}

/** "3/5" with what is being counted, e.g. habits done today. */
export function progressFact(done: number, total: number, unit: string): CompactFact {
  if (total === 0) return quietFact(`No ${unit}`)
  return fact(`${done}/${total}`, unit)
}
