import { useEffect } from 'react'
import { act, cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import PhoneWidgetFrame from './PhoneWidgetFrame'

// jsdom has no Web Animations, so open/close are instant here; what matters
// is the structure: one widget instance throughout, a modal dialog while
// expanded, Escape/back to close, and focus back on the card.

const mounts = vi.fn()

function Probe({ compact }: { compact: boolean }) {
  useEffect(() => { mounts() }, [])
  return <p>{compact ? 'one fact' : 'full widget'}</p>
}

function renderFrame(props: Partial<React.ComponentProps<typeof PhoneWidgetFrame>> = {}) {
  const handlers = { onMove: vi.fn(), onSize: vi.fn(), onHide: vi.fn() }
  render(
    <PhoneWidgetFrame
      id="money"
      label="Money"
      size="small"
      editing={false}
      canMoveUp
      canMoveDown
      {...handlers}
      {...props}
    >
      {({ compact }) => <Probe compact={compact} />}
    </PhoneWidgetFrame>,
  )
  return handlers
}

afterEach(() => {
  cleanup()
  mounts.mockClear()
  document.documentElement.style.overflow = ''
})

describe('PhoneWidgetFrame', () => {
  it('a small card shows one fact and expands into a dialog without remounting the widget', () => {
    renderFrame()
    expect(screen.getByText('one fact')).toBeTruthy()
    expect(screen.queryByRole('dialog')).toBeNull()

    fireEvent.click(screen.getByRole('button', { name: 'Open Money' }))
    expect(screen.getByRole('dialog', { name: 'Money' })).toBeTruthy()
    expect(screen.getByText('full widget')).toBeTruthy()
    expect(document.documentElement.style.overflow).toBe('hidden')
    expect(mounts).toHaveBeenCalledTimes(1)
  })

  it('closes with Escape and the back button, returning focus to the card', () => {
    renderFrame()
    const trigger = screen.getByRole('button', { name: 'Open Money' })

    fireEvent.click(trigger)
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'Home' }))
    act(() => { fireEvent.keyDown(document, { key: 'Escape' }) })
    expect(screen.queryByRole('dialog')).toBeNull()
    expect(screen.getByText('one fact')).toBeTruthy()
    expect(document.activeElement).toBe(trigger)
    expect(document.documentElement.style.overflow).toBe('')

    fireEvent.click(trigger)
    act(() => { fireEvent.click(screen.getByRole('button', { name: 'Home' })) })
    expect(screen.queryByRole('dialog')).toBeNull()
    expect(mounts).toHaveBeenCalledTimes(1)
  })

  it('a wide card shows the full widget and is not a button', () => {
    renderFrame({ size: 'wide' })
    expect(screen.getByText('full widget')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Open Money' })).toBeNull()
  })

  it('edit mode offers Small/Wide, move and hide as 44px tap targets, not expand', () => {
    const { onMove, onSize, onHide } = renderFrame({ editing: true, canMoveUp: false })
    expect(screen.queryByRole('button', { name: 'Open Money' })).toBeNull()
    expect(screen.getByRole('button', { name: 'Money: Small' }).getAttribute('aria-pressed')).toBe('true')
    expect((screen.getByRole('button', { name: 'Move Money up' }) as HTMLButtonElement).disabled).toBe(true)

    fireEvent.click(screen.getByRole('button', { name: 'Money: Wide' }))
    fireEvent.click(screen.getByRole('button', { name: 'Move Money down' }))
    fireEvent.click(screen.getByRole('button', { name: 'Hide Money' }))
    expect(onSize).toHaveBeenCalledWith('money', 'wide')
    expect(onMove).toHaveBeenCalledWith('money', 1)
    expect(onHide).toHaveBeenCalledWith('money')
    for (const name of ['Money: Wide', 'Move Money down', 'Hide Money']) {
      expect(screen.getByRole('button', { name }).className).toMatch(/(min-h-11|size-11)/)
    }
  })
})
