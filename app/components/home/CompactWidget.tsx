import type { ReactNode } from 'react'
import type { UiAccent } from '@/lib/theme'
import { ACCENT_TEXT } from '@/lib/theme'

/**
 * A half-width phone Home card, like an iPhone small widget: the widget's
 * name and ONE key fact (`value`, with an optional `detail` line), or a
 * small visual (`children`, e.g. the launcher's 2×2 folders). It is never
 * interactive: PhoneWidgetFrame lays a single "Open {widget}" button over
 * it that expands the full widget.
 *
 * Type uses the body/headline tokens rather than text-xs/text-sm, which the
 * phone rules in workspace-ui.css enlarge for full widgets.
 */
export default function CompactWidget({
  title,
  icon,
  accent = 'neutral',
  value,
  detail,
  tone = 'default',
  children,
}: {
  title: string
  icon?: ReactNode
  accent?: UiAccent
  /** The one fact: a number, an amount, a time. Null while loading or empty. */
  value?: ReactNode
  /** One or two lines of context under the value. */
  detail?: ReactNode
  /** `muted` for loading / empty / error states. */
  tone?: 'default' | 'muted' | 'alert'
  children?: ReactNode
}) {
  return (
    <section
      data-ui="widget-card"
      data-compact-widget=""
      className="flex h-full min-h-36 min-w-0 flex-col gap-2 rounded-xl border border-outline-variant bg-surface-container-low p-3"
    >
      <h2 className="flex min-w-0 items-center gap-1.5 font-display text-body-sm font-semibold text-on-surface">
        {icon && <span className={`shrink-0 ${ACCENT_TEXT[accent]}`}>{icon}</span>}
        <span className="min-w-0 truncate">{title}</span>
      </h2>
      {children}
      {(value != null || detail != null) && (
        <div className="mt-auto min-w-0">
          {value != null && (
            <p
              className={`line-clamp-2 font-display text-headline-md tabular-nums wrap-anywhere ${
                tone === 'muted' ? 'text-on-surface-variant' : tone === 'alert' ? 'text-error' : 'text-on-surface'
              }`}
            >
              {value}
            </p>
          )}
          {detail != null && <p className="line-clamp-2 text-body-sm wrap-anywhere text-on-surface-variant">{detail}</p>}
        </div>
      )}
    </section>
  )
}
