'use client'

import { useCallback, useEffect, useLayoutEffect, useRef, useState, type KeyboardEvent, type PointerEvent as ReactPointerEvent, type ReactNode } from 'react'
import { flushSync } from 'react-dom'
import { ArrowDown, ArrowUp, ChevronLeft, EyeOff } from 'lucide-react'
import {
  COLLAPSE_MS,
  EXPAND_MS,
  FADE_MS,
  SWIPE_CLOSE_PX,
  collapseKeyframes,
  expandKeyframes,
  prefersReducedMotion,
} from '@/lib/home/expand-motion'
import type { PhoneWidgetSize } from '@/lib/home/phone-layout'

export interface PhoneWidgetFrameProps {
  id: string
  label: string
  size: PhoneWidgetSize
  editing: boolean
  canMoveUp: boolean
  canMoveDown: boolean
  onMove: (id: string, direction: -1 | 1) => void
  onSize: (id: string, size: PhoneWidgetSize) => void
  onHide: (id: string) => void
  /**
   * `height` is the layer's height while expanded (undefined otherwise), so a
   * widget sized by widgetDensity shows its fuller, taller content there.
   */
  children: (props: { compact: boolean; width: number | undefined; height: number | undefined }) => ReactNode
}

const EASE_OUT = 'cubic-bezier(0.2, 0.8, 0.2, 1)'
const EASE_IN_OUT = 'cubic-bezier(0.4, 0, 0.2, 1)'
const FOCUSABLE = 'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])'

function viewport() {
  return { width: window.innerWidth, height: window.innerHeight }
}

/**
 * One cell of the phone Home grid. A wide widget renders in full. A small
 * one shows a single key fact (`compact`) and the whole card is a button
 * that expands it into a full-page layer above Home.
 *
 * The layer is the *same element* switched to `position: fixed`, not a
 * portal: the widget instance never remounts, so expanding doesn't refetch
 * its data or lose its state, and the grid cell keeps its height as a
 * placeholder so Home doesn't reflow underneath. The tree shape is kept
 * identical in every state (conditional slots are `null`, never removed)
 * for the same reason. The container query context (`home-widget`) lives on
 * the scroll box, not the cell, because a size container would trap the
 * fixed layer inside the cell.
 */
export default function PhoneWidgetFrame({
  id,
  label,
  size,
  editing,
  canMoveUp,
  canMoveDown,
  onMove,
  onSize,
  onHide,
  children,
}: PhoneWidgetFrameProps) {
  const small = size === 'small'
  const [expanded, setExpanded] = useState(false)
  const [placeholderHeight, setPlaceholderHeight] = useState<number | undefined>(undefined)
  const [width, setWidth] = useState<number | undefined>(undefined)
  const [expandedHeight, setExpandedHeight] = useState<number | undefined>(undefined)
  const cellRef = useRef<HTMLDivElement | null>(null)
  const layerRef = useRef<HTMLDivElement | null>(null)
  const scrollRef = useRef<HTMLDivElement | null>(null)
  const triggerRef = useRef<HTMLButtonElement | null>(null)
  const closeRef = useRef<HTMLButtonElement | null>(null)
  const originRef = useRef<DOMRect | null>(null)
  const closingRef = useRef(false)
  const swipeRef = useRef<{ pointerId: number; startY: number; dy: number } | null>(null)

  useEffect(() => {
    const node = scrollRef.current
    if (!node || typeof ResizeObserver === 'undefined') return
    const observer = new ResizeObserver(([entry]) => {
      const next = Math.round(entry.contentRect.width)
      if (next > 0) setWidth(next)
    })
    observer.observe(node)
    return () => observer.disconnect()
  }, [])

  const open = useCallback(() => {
    const layer = layerRef.current
    if (!layer || expanded) return
    const rect = layer.getBoundingClientRect()
    originRef.current = rect
    setPlaceholderHeight(rect.height)
    setExpandedHeight(window.innerHeight)
    setExpanded(true)
  }, [expanded])

  // Runs before paint, so the first painted frame of the layer is already
  // the card-sized start of the animation rather than a flash of full page.
  useLayoutEffect(() => {
    if (!expanded) return
    const layer = layerRef.current
    const origin = originRef.current
    closeRef.current?.focus({ preventScroll: true })
    if (layer && origin && typeof layer.animate === 'function') {
      if (prefersReducedMotion()) {
        layer.animate([{ opacity: 0 }, { opacity: 1 }], { duration: FADE_MS, easing: 'ease-out' })
      } else {
        layer.animate(expandKeyframes(origin, viewport()), { duration: EXPAND_MS, easing: EASE_OUT })
      }
    }
    // The page beneath must not scroll: the card has to be where it was when
    // the layer collapses back into it.
    // `scrollbar-gutter` keeps a classic scrollbar's space, so hiding it
    // doesn't reflow the page (and shift the card) underneath the layer.
    const root = document.documentElement
    const previous = { overflow: root.style.overflow, gutter: root.style.scrollbarGutter }
    root.style.scrollbarGutter = 'stable'
    root.style.overflow = 'hidden'
    return () => {
      root.style.overflow = previous.overflow
      root.style.scrollbarGutter = previous.gutter
    }
  }, [expanded])

  const close = useCallback((offsetY = 0) => {
    const layer = layerRef.current
    const cell = cellRef.current
    if (!expanded || closingRef.current) return
    closingRef.current = true

    const finish = (animation?: Animation) => {
      flushSync(() => {
        setExpanded(false)
        setPlaceholderHeight(undefined)
      })
      // Only now: with `fill: forwards` the end frame holds until the layer
      // is back in the grid, so there's no flash between the two.
      animation?.cancel()
      if (layer) layer.style.transform = ''
      closingRef.current = false
      triggerRef.current?.focus({ preventScroll: true })
    }

    if (!layer || !cell || typeof layer.animate !== 'function') {
      finish()
      return
    }
    layer.style.transform = ''
    const animation = prefersReducedMotion()
      ? layer.animate([{ opacity: 1 }, { opacity: 0 }], { duration: FADE_MS, easing: 'ease-in', fill: 'forwards' })
      : layer.animate(collapseKeyframes(cell.getBoundingClientRect(), viewport(), offsetY), {
          duration: COLLAPSE_MS,
          easing: EASE_IN_OUT,
          fill: 'forwards',
        })
    animation.onfinish = () => finish(animation)
    animation.oncancel = () => { closingRef.current = false }
  }, [expanded])

  useEffect(() => {
    if (!expanded) return
    const onKey = (event: globalThis.KeyboardEvent) => {
      if (event.key === 'Escape') {
        event.preventDefault()
        close()
      }
    }
    document.addEventListener('keydown', onKey)
    return () => document.removeEventListener('keydown', onKey)
  }, [expanded, close])

  // Keep Tab inside the open layer (it is a modal dialog).
  const trapFocus = useCallback((event: KeyboardEvent<HTMLDivElement>) => {
    if (!expanded || event.key !== 'Tab') return
    const items = [...(layerRef.current?.querySelectorAll<HTMLElement>(FOCUSABLE) ?? [])]
    if (items.length === 0) return
    const first = items[0]
    const last = items[items.length - 1]
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault()
      last.focus()
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault()
      first.focus()
    }
  }, [expanded])

  // Swipe down on the layer's header to close, like a sheet.
  const onSwipeStart = (event: ReactPointerEvent<HTMLDivElement>) => {
    if ((event.target as HTMLElement).closest('button')) return
    swipeRef.current = { pointerId: event.pointerId, startY: event.clientY, dy: 0 }
    try {
      event.currentTarget.setPointerCapture(event.pointerId)
    } catch {
      // Synthetic or already-ended pointers can't be captured; the swipe still works without it.
    }
  }
  const onSwipeMove = (event: ReactPointerEvent<HTMLDivElement>) => {
    const swipe = swipeRef.current
    const layer = layerRef.current
    if (!swipe || swipe.pointerId !== event.pointerId || !layer) return
    swipe.dy = Math.max(0, event.clientY - swipe.startY)
    layer.style.transform = `translateY(${swipe.dy}px)`
  }
  const onSwipeEnd = (event: ReactPointerEvent<HTMLDivElement>) => {
    const swipe = swipeRef.current
    const layer = layerRef.current
    if (!swipe || swipe.pointerId !== event.pointerId) return
    swipeRef.current = null
    // A fast flick may deliver few or no moves, so measure the release too.
    if (event.type === 'pointerup') swipe.dy = Math.max(swipe.dy, event.clientY - swipe.startY)
    if (swipe.dy >= SWIPE_CLOSE_PX) {
      close(swipe.dy)
    } else if (layer && swipe.dy > 0) {
      layer.style.transform = ''
      if (typeof layer.animate === 'function') {
        layer.animate([{ transform: `translateY(${swipe.dy}px)` }, { transform: 'translateY(0px)' }], { duration: 180, easing: EASE_OUT })
      }
    }
  }

  return (
    <div
      ref={cellRef}
      data-home-widget={id}
      className={[
        'relative flex min-w-0 flex-col',
        small ? 'col-span-1' : 'col-span-2',
        editing ? 'gap-1.5' : 'has-[[data-phone-scroll]:empty]:hidden',
      ].join(' ')}
      style={{ minHeight: placeholderHeight }}
    >
      {editing ? (
        <div role="group" aria-label={`${label} layout`} className="flex flex-wrap items-center gap-1 rounded-lg border border-outline-variant bg-surface-container-high p-1">
          <div className="flex grow basis-36 rounded-md bg-surface-container-highest p-0.5">
            {(['small', 'wide'] as const).map((option) => (
              <button
                key={option}
                type="button"
                aria-pressed={size === option}
                aria-label={`${label}: ${option === 'small' ? 'Small' : 'Wide'}`}
                onClick={() => onSize(id, option)}
                className={`min-h-11 flex-1 rounded-sm px-2 text-body-sm font-medium transition-colors ${
                  size === option ? 'bg-surface-container-low text-on-surface shadow-sm' : 'text-on-surface-variant'
                }`}
              >
                {option === 'small' ? 'Small' : 'Wide'}
              </button>
            ))}
          </div>
          <div className="flex grow justify-end">
            {[
              { name: `Move ${label} up`, Icon: ArrowUp, disabled: !canMoveUp, action: () => onMove(id, -1) },
              { name: `Move ${label} down`, Icon: ArrowDown, disabled: !canMoveDown, action: () => onMove(id, 1) },
              { name: `Hide ${label}`, Icon: EyeOff, disabled: false, action: () => onHide(id) },
            ].map(({ name, Icon, disabled, action }) => (
              <button
                key={name}
                type="button"
                aria-label={name}
                title={name}
                disabled={disabled}
                onClick={action}
                className="grid size-11 place-items-center rounded-md text-on-surface-variant transition-colors hover:bg-surface-container-highest disabled:opacity-30"
              >
                <Icon className="size-4" />
              </button>
            ))}
          </div>
        </div>
      ) : null}

      <div
        ref={layerRef}
        role={expanded ? 'dialog' : undefined}
        aria-modal={expanded ? true : undefined}
        aria-label={expanded ? label : undefined}
        data-phone-expanded={expanded ? '' : undefined}
        onKeyDown={trapFocus}
        className={expanded
          ? 'fixed inset-0 z-50 flex flex-col bg-surface will-change-transform'
          : `flex flex-1 flex-col ${editing ? 'pointer-events-none select-none' : ''}`}
      >
        {expanded ? (
          <div
            className="flex shrink-0 touch-none flex-col px-2 pt-[env(safe-area-inset-top)]"
            onPointerDown={onSwipeStart}
            onPointerMove={onSwipeMove}
            onPointerUp={onSwipeEnd}
            onPointerCancel={onSwipeEnd}
          >
            <span aria-hidden="true" className="mx-auto mt-1.5 h-1 w-9 rounded-full bg-outline-variant" />
            <div className="flex items-center">
              <button
                ref={closeRef}
                type="button"
                onClick={() => close()}
                className="flex min-h-11 items-center gap-0.5 rounded-md pr-3 text-body-md font-medium text-primary-container"
              >
                <ChevronLeft className="size-5" aria-hidden="true" />
                Home
              </button>
            </div>
          </div>
        ) : null}
        <div
          ref={scrollRef}
          data-phone-scroll=""
          className={expanded
            ? 'min-h-0 flex-1 overflow-y-auto overscroll-contain px-4 pb-[calc(1rem+env(safe-area-inset-bottom))]'
            : 'flex flex-1 flex-col [&>*]:flex-1'}
          style={{ containerType: 'inline-size', containerName: 'home-widget' }}
        >
          {children({ compact: small && !expanded, width, height: expanded ? expandedHeight : undefined })}
        </div>
      </div>

      {small && !editing ? (
        <button
          ref={triggerRef}
          type="button"
          aria-label={`Open ${label}`}
          aria-haspopup="dialog"
          aria-expanded={expanded}
          onClick={open}
          className="absolute inset-0 rounded-xl focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary-container"
        />
      ) : null}
    </div>
  )
}
