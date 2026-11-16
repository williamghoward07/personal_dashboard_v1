'use client'

import { useCallback, useMemo, useState, type ReactNode } from 'react'
import { Check, Eye, RotateCcw } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { hiddenWidgets, homeWidgetLabel, setWidgetHidden, visibleWidgets, type HomeLayoutEntry } from '@/lib/home/layout'
import {
  isSeedPhoneLayout,
  movePhoneWidget,
  phoneMoveBounds,
  phoneSize,
  resolvePhoneLayout,
  seedPhoneLayout,
  setPhoneWidgetSize,
  type PhoneWidgetSize,
} from '@/lib/home/phone-layout'
import { useAppSettings } from '../settings/SettingsProvider'
import HomeHeader from './HomeHeader'
import PhoneWidgetFrame from './PhoneWidgetFrame'
import { homeWidgetComponent } from './widget-registry'

/**
 * Home on a phone (< 768px): a 2-column grid of small (one fact, tap to
 * expand) and wide (full) widgets, saved in `user_settings.home_layout_phone`
 * and never touching the desktop `home_layout`. Until the first phone edit,
 * the arrangement is derived from the desktop order (resolvePhoneLayout).
 *
 * Customising uses taps (Small/Wide, move up/down, hide), not drag-resize.
 */
export default function PhoneHomeGrid({ heading, query }: { heading: ReactNode; query: ReactNode }) {
  const { settings, error, updateSettings } = useAppSettings()
  const [editing, setEditing] = useState(false)
  const [pending, setPending] = useState<HomeLayoutEntry[] | null>(null)

  const saved = useMemo(
    () => resolvePhoneLayout(settings.home_layout_phone, settings.home_layout),
    [settings.home_layout_phone, settings.home_layout],
  )
  const layout = pending ?? saved
  const visible = useMemo(() => visibleWidgets(layout), [layout])
  const hidden = useMemo(() => hiddenWidgets(layout), [layout])

  const persist = useCallback(
    async (next: HomeLayoutEntry[]) => {
      setPending(next)
      await updateSettings({ home_layout_phone: next })
      setPending((current) => (current === next ? null : current))
    },
    [updateSettings],
  )

  const handleMove = useCallback((id: string, direction: -1 | 1) => void persist(movePhoneWidget(layout, id, direction)), [layout, persist])
  const handleSize = useCallback((id: string, size: PhoneWidgetSize) => void persist(setPhoneWidgetSize(layout, id, size)), [layout, persist])
  const handleHide = useCallback((id: string) => void persist(setWidgetHidden(layout, id, true)), [layout, persist])
  const handleRestore = useCallback((id: string) => void persist(setWidgetHidden(layout, id, false)), [layout, persist])

  return (
    <div className="flex flex-1 flex-col gap-3">
      <HomeHeader heading={heading} query={query} onCustomise={editing ? undefined : () => setEditing(true)} />

      {editing && (
        <div className="flex flex-wrap items-center justify-end gap-2">
          <span className="mr-auto text-body-sm text-on-surface-variant">Arranging phone Home</span>
          <Button
            variant="quiet"
            size="sm"
            className="min-h-11"
            onClick={() => void persist(seedPhoneLayout(settings.home_layout))}
            disabled={isSeedPhoneLayout(layout, settings.home_layout)}
            title="Match the computer's order, with default sizes"
          >
            <RotateCcw className="h-3.5 w-3.5" />
            Reset
          </Button>
          <Button variant="secondary" size="sm" className="min-h-11" onClick={() => setEditing(false)}>
            <Check className="h-3.5 w-3.5" />
            Done
          </Button>
        </div>
      )}

      {editing && error ? (
        <p className="text-body-sm text-error" role="status">
          Couldn&apos;t save your layout: {error}
        </p>
      ) : null}

      {editing && hidden.length > 0 ? (
        <div className="flex flex-wrap items-center gap-2 rounded-xl border border-dashed border-outline-variant p-3">
          <span className="text-body-sm text-on-surface-variant">Hidden</span>
          {hidden.map((entry) => (
            <button
              key={entry.id}
              type="button"
              onClick={() => handleRestore(entry.id)}
              className="flex min-h-11 items-center gap-1.5 rounded-full border border-outline-variant bg-surface-container-high px-3 text-body-sm text-on-surface-variant transition-colors hover:border-primary-container hover:text-primary-container"
            >
              <Eye className="h-3.5 w-3.5" />
              {homeWidgetLabel(entry.id)}
            </button>
          ))}
        </div>
      ) : null}

      <div className="grid grid-cols-2 items-stretch gap-card-gap">
        {visible.map((entry) => {
          const Widget = homeWidgetComponent(entry.id)
          if (!Widget) return null
          const { canMoveUp, canMoveDown } = phoneMoveBounds(layout, entry.id)
          const size = phoneSize(entry)
          return (
            <PhoneWidgetFrame
              key={entry.id}
              id={entry.id}
              label={homeWidgetLabel(entry.id)}
              size={size}
              editing={editing}
              canMoveUp={canMoveUp}
              canMoveDown={canMoveDown}
              onMove={handleMove}
              onSize={handleSize}
              onHide={handleHide}
            >
              {({ compact, width, height }) => <Widget compact={compact} width={width} height={height} span={size === 'wide' ? 2 : 1} />}
            </PhoneWidgetFrame>
          )
        })}
      </div>

      {visible.length === 0 ? (
        <p className="text-body-sm text-on-surface-variant">
          Every widget is hidden. {editing ? 'Pick one above to bring it back.' : 'Use Customise to bring one back.'}
        </p>
      ) : null}
    </div>
  )
}
