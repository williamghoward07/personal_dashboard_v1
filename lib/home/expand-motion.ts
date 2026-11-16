// Keyframes for the phone Home "tap to expand" flow: the widget's layer is
// a full-viewport fixed element whose top-left corner starts on the card
// (translate) and whose visible area starts as the card (clip-path), so the
// card appears to grow from its grid position into the page. Clipping
// rather than scaling keeps text crisp and undistorted mid-animation.

export interface Box {
  left: number
  top: number
  width: number
  height: number
}

export interface Viewport {
  width: number
  height: number
}

export const CARD_RADIUS = 12

/** The collapsed (card) frame and the expanded (full-viewport) frame. */
export function expandKeyframes(card: Box, viewport: Viewport, offsetY = 0): [Keyframe, Keyframe] {
  const right = Math.max(0, Math.round(viewport.width - card.width))
  const bottom = Math.max(0, Math.round(viewport.height - card.height))
  return [
    {
      transform: `translate(${Math.round(card.left)}px, ${Math.round(card.top)}px)`,
      clipPath: `inset(0px ${right}px ${bottom}px 0px round ${CARD_RADIUS}px)`,
    },
    {
      transform: `translate(0px, ${Math.round(offsetY)}px)`,
      clipPath: 'inset(0px 0px 0px 0px round 0px)',
    },
  ]
}

/** Collapsing runs the same frames backwards, from wherever a swipe left the layer. */
export function collapseKeyframes(card: Box, viewport: Viewport, offsetY = 0): Keyframe[] {
  return expandKeyframes(card, viewport, offsetY).reverse()
}

export const EXPAND_MS = 340
export const COLLAPSE_MS = 280
export const FADE_MS = 160
/** A downward drag on the layer's header past this closes it. */
export const SWIPE_CLOSE_PX = 96

export function prefersReducedMotion(): boolean {
  return typeof window !== 'undefined' && Boolean(window.matchMedia?.('(prefers-reduced-motion: reduce)').matches)
}
