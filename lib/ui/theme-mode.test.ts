import { describe, expect, it } from 'vitest'
import { THEME_INIT_SCRIPT, THEME_STORAGE_KEY, parseThemeMode } from './theme-mode'

describe('parseThemeMode', () => {
  it('accepts dark and falls back to light for anything else', () => {
    expect(parseThemeMode('dark')).toBe('dark')
    expect(parseThemeMode('light')).toBe('light')
    expect(parseThemeMode(null)).toBe('light')
    expect(parseThemeMode('solarized')).toBe('light')
  })
})

describe('THEME_INIT_SCRIPT', () => {
  it('reads the same key the toggle writes', () => {
    expect(THEME_INIT_SCRIPT).toContain(JSON.stringify(THEME_STORAGE_KEY))
  })
})
