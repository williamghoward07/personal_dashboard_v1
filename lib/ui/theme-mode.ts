// Light/dark choice for the signed-in workspace pages. Stored in localStorage
// (per browser) so it needs no migration, and applied as `data-theme` on <html>
// before first paint by THEME_INIT_SCRIPT, so there is no flash on load.

export type ThemeMode = 'light' | 'dark'

export const THEME_STORAGE_KEY = 'study-copilot-theme'

export function parseThemeMode(value: unknown): ThemeMode {
  return value === 'dark' ? 'dark' : 'light'
}

/** Inline script for <head>: must stay dependency-free and never throw. */
export const THEME_INIT_SCRIPT = `try{var t=localStorage.getItem(${JSON.stringify(
  THEME_STORAGE_KEY,
)});document.documentElement.dataset.theme=t==='dark'?'dark':'light'}catch(e){}`

export function readThemeMode(): ThemeMode {
  if (typeof document === 'undefined') return 'light'
  return parseThemeMode(document.documentElement.dataset.theme)
}

export function applyThemeMode(mode: ThemeMode): void {
  document.documentElement.dataset.theme = mode
  try {
    localStorage.setItem(THEME_STORAGE_KEY, mode)
  } catch {
    // Private mode / storage blocked: the choice still applies this session.
  }
  window.dispatchEvent(new Event(THEME_CHANGE_EVENT))
}

const THEME_CHANGE_EVENT = 'study-copilot-theme-change'

export function subscribeThemeMode(onChange: () => void): () => void {
  window.addEventListener(THEME_CHANGE_EVENT, onChange)
  return () => window.removeEventListener(THEME_CHANGE_EVENT, onChange)
}
