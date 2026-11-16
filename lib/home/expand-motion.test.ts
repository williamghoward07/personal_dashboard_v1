import { describe, expect, it } from 'vitest'
import { collapseKeyframes, expandKeyframes } from './expand-motion'

const card = { left: 16, top: 300.4, width: 171, height: 150 }
const viewport = { width: 390, height: 844 }

describe('expandKeyframes', () => {
  it('starts as the card and ends as the full viewport', () => {
    const [from, to] = expandKeyframes(card, viewport)
    expect(from).toEqual({ transform: 'translate(16px, 300px)', clipPath: 'inset(0px 219px 694px 0px round 12px)' })
    expect(to).toEqual({ transform: 'translate(0px, 0px)', clipPath: 'inset(0px 0px 0px 0px round 0px)' })
  })

  it('never produces a negative inset for a card wider than the viewport', () => {
    const [from] = expandKeyframes({ ...card, width: 500, height: 900 }, viewport)
    expect(from.clipPath).toBe('inset(0px 0px 0px 0px round 12px)')
  })

  it('collapses backwards from a swiped-down position', () => {
    const [from, to] = collapseKeyframes(card, viewport, 120)
    expect(from.transform).toBe('translate(0px, 120px)')
    expect(to.transform).toBe('translate(16px, 300px)')
  })
})
