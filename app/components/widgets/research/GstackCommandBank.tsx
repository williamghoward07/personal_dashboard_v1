'use client'

import { useMemo, useState } from 'react'
import { Search, SquareTerminal } from 'lucide-react'
import type { UiAccent } from '@/lib/theme'
import {
  GSTACK_COMMANDS,
  GSTACK_PACKS,
  GSTACK_SOURCE,
  GSTACK_STATUS_LABEL,
  filterGstackCommands,
  type GstackStatus,
  type GstackStatusFilter,
} from '@/lib/research/gstack-commands'
import { Input } from '@/components/ui/input'
import { FilterTabs } from '@/components/ui/filter-tabs'
import { StatusBadge } from '@/components/ui/status-badge'
import WidgetCard from '../../WidgetCard'

const STATUS_ACCENT: Record<GstackStatus, UiAccent> = {
  installed: 'mint',
  overlaps: 'blue',
  setup: 'amber',
  'not-tried': 'neutral',
}

const STATUS_ORDER: GstackStatus[] = ['installed', 'overlaps', 'setup', 'not-tried']

// Reference list of every gstack slash command (lib/research/gstack-commands.ts),
// grouped by gstack's own packs, with a search box and a status filter.
export default function GstackCommandBank() {
  const [query, setQuery] = useState('')
  const [status, setStatus] = useState<GstackStatusFilter>('all')

  const visible = useMemo(() => filterGstackCommands(GSTACK_COMMANDS, query, status), [query, status])

  const options = useMemo(
    () => [
      { value: 'all' as const, label: 'All', count: GSTACK_COMMANDS.length },
      ...STATUS_ORDER.map((s) => ({
        value: s,
        label: GSTACK_STATUS_LABEL[s],
        count: GSTACK_COMMANDS.filter((c) => c.status === s).length,
      })),
    ],
    [],
  )

  return (
    <WidgetCard
      title="gstack command bank"
      icon={<SquareTerminal className="h-4 w-4" />}
      accent="pink"
      className="sm:col-span-2 xl:col-span-4"
    >
      <div className="flex flex-col gap-4">
        <p className="text-xs text-on-surface-variant">
          Every slash command in{' '}
          <a
            href={GSTACK_SOURCE.repo}
            target="_blank"
            rel="noreferrer"
            className="text-research-pink hover:underline"
          >
            garrytan/gstack
          </a>{' '}
          at commit <code className="font-mono">{GSTACK_SOURCE.commit}</code>, reviewed{' '}
          {GSTACK_SOURCE.reviewedOn}. Lean versions of the installed ones live in{' '}
          <code className="font-mono">~/claude-brain/skills/</code>.
        </p>

        <div className="flex flex-wrap items-center gap-3">
          <div className="relative w-full max-w-xs">
            <Search
              className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-outline"
              aria-hidden
            />
            <Input
              type="search"
              accent="pink"
              size="sm"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search commands"
              aria-label="Search gstack commands"
              className="pl-9"
            />
          </div>
          <FilterTabs
            size="compact"
            accent="pink"
            aria-label="Filter by status"
            value={status}
            onChange={setStatus}
            options={options}
          />
        </div>

        {visible.length === 0 ? (
          <p>No commands match.</p>
        ) : (
          GSTACK_PACKS.map((pack) => {
            const items = visible.filter((c) => c.pack === pack.id)
            if (items.length === 0) return null
            return (
              <section key={pack.id} className="flex flex-col gap-2">
                <div className="flex flex-wrap items-baseline gap-x-2">
                  <h3 className="label-caps text-on-surface">{pack.label}</h3>
                  <span className="text-xs text-outline">{pack.blurb}</span>
                </div>
                <ul className="grid grid-cols-1 gap-3 lg:grid-cols-2 xl:grid-cols-3">
                  {items.map((c) => (
                    <li
                      key={c.name}
                      className="flex flex-col gap-1 rounded-xl border border-outline-variant bg-surface-container p-4"
                    >
                      <div className="flex items-start justify-between gap-2">
                        <code className="font-mono text-sm font-semibold text-on-surface">/{c.name}</code>
                        <StatusBadge size="sm" accent={STATUS_ACCENT[c.status]} className="shrink-0">
                          {GSTACK_STATUS_LABEL[c.status]}
                        </StatusBadge>
                      </div>
                      <p className="text-sm text-on-surface-variant">{c.what}</p>
                      <p className="text-xs text-on-surface-variant">
                        <span className="font-semibold text-on-surface">Use it when:</span> {c.when}
                      </p>
                      {c.note && <p className="text-xs text-outline">{c.note}</p>}
                    </li>
                  ))}
                </ul>
              </section>
            )
          })
        )}
      </div>
    </WidgetCard>
  )
}
