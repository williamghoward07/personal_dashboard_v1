import { afterEach, describe, expect, it } from 'vitest'
import { cleanup, fireEvent, render } from '@testing-library/react'
import { GSTACK_COMMANDS } from '@/lib/research/gstack-commands'
import GstackCommandBank from './GstackCommandBank'

afterEach(cleanup)

describe('GstackCommandBank', () => {
  it('renders every command and the source commit', () => {
    const { container, getByText } = render(<GstackCommandBank />)
    expect(container.querySelectorAll('li')).toHaveLength(GSTACK_COMMANDS.length)
    expect(getByText('ae125f2')).toBeTruthy()
  })

  it('narrows the list with a status tab', () => {
    const { container, getByRole } = render(<GstackCommandBank />)
    fireEvent.click(getByRole('button', { name: /Installed/ }))
    expect(container.querySelectorAll('li')).toHaveLength(5)
  })

  it('shows an empty message for a query with no match', () => {
    const { getByLabelText, getByText } = render(<GstackCommandBank />)
    fireEvent.change(getByLabelText('Search gstack commands'), { target: { value: 'zzzz' } })
    expect(getByText('No commands match.')).toBeTruthy()
  })
})
