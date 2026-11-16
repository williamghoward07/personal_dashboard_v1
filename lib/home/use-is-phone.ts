'use client'

import { useSyncExternalStore } from 'react'
import { PHONE_MEDIA_QUERY } from './phone-layout'

function subscribe(onChange: () => void) {
  if (typeof window === 'undefined' || !window.matchMedia) return () => {}
  const query = window.matchMedia(PHONE_MEDIA_QUERY)
  query.addEventListener('change', onChange)
  return () => query.removeEventListener('change', onChange)
}

function getSnapshot(): boolean {
  return typeof window !== 'undefined' && Boolean(window.matchMedia?.(PHONE_MEDIA_QUERY).matches)
}

/**
 * Phone (viewport < 768px) or not, by viewport rather than user agent so a
 * narrow desktop window gets the phone layout too. `null` during server
 * render and hydration, when the viewport is unknown: render neither grid
 * then, or every widget would mount twice and refetch.
 */
export function useIsPhone(): boolean | null {
  return useSyncExternalStore<boolean | null>(subscribe, getSnapshot, () => null)
}
