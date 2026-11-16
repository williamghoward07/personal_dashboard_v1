'use client'

import { useCallback, useEffect, useState } from 'react'
import { supabase } from '@/lib/supabase'
import { defaultSettings, parseUserSettings, type UserSettings } from './schema'

export type UserSettingsPatch = Partial<UserSettings>

export interface UseSettingsResult {
  settings: UserSettings
  loading: boolean
  error: string | null
  refresh: () => void
  updateSettings: (patch: UserSettingsPatch) => Promise<void>
}

const BASE_COLUMNS = 'home_layout, hidden_nav_items, launcher_link_ids, calendar_view, work_filter, week_one_start'
// Added by 20261116000000_home_layout_phone.sql, which may not be applied yet.
const SELECT_COLUMNS = `${BASE_COLUMNS}, home_layout_phone`

type SettingsRead = { data: unknown; error: { message: string; code?: string } | null }

function readSettings(columns: string): Promise<SettingsRead> {
  return supabase.from('user_settings').select(columns).maybeSingle() as unknown as Promise<SettingsRead>
}

/** Postgres "undefined column" for the phone layout: re-read without it. */
function missingPhoneColumn(error: SettingsRead['error']) {
  return Boolean(error && (error.code === '42703' || error.message.includes('home_layout_phone')))
}

// `user_settings` (supabase/migrations/20260920000000_user_settings.sql) is
// applied by hand, per this repo's convention, so the table may not exist
// yet — or may exist with no row for this user — the first (or every) time
// this hook runs. Any read failure falls back to schema.ts's defaults
// silently: a missing migration must never be the thing that breaks the
// settings-dependent UI (home layout, nav visibility, the launcher).
//
// The write path (optimistic update, then persist, then roll back +
// surface an error on failure) follows lib/workspaces/use-workspaces.ts:87-101.
// It persists only the keys in the patch, never the whole in-memory object.
export function useSettings(): UseSettingsResult {
  const [settings, setSettings] = useState<UserSettings>(defaultSettings())
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const refresh = useCallback(() => {
    readSettings(SELECT_COLUMNS)
      .then((result) => missingPhoneColumn(result.error) ? readSettings(BASE_COLUMNS) : result)
      .then(({ data, error: fetchError }) => {
        // fetchError covers: table doesn't exist yet, no permission, or
        // any other read failure. In every case, fall back to defaults
        // rather than surfacing an error — this is expected until the
        // migration is applied by hand.
        setSettings(fetchError ? defaultSettings() : parseUserSettings(data as Parameters<typeof parseUserSettings>[0]))
        setLoading(false)
      })
  }, [])

  useEffect(() => {
    refresh()
  }, [refresh])

  const updateSettings = useCallback(
    async (patch: UserSettingsPatch) => {
      const previous = settings
      const next: UserSettings = { ...previous, ...patch }
      setSettings(next)
      setError(null)

      // Only the patched columns: after a failed read `previous` is all
      // defaults, and writing it back would wipe the stored layout, launcher
      // and week one. The row is keyed by user_id (default auth.uid()), and
      // every other column has a default, so a first insert of a partial row
      // is valid.
      const { error: upsertError } = await supabase
        .from('user_settings')
        .upsert({ ...patch, updated_at: new Date().toISOString() }, { onConflict: 'user_id' })

      if (upsertError) {
        setSettings(previous)
        setError(upsertError.message)
      }
    },
    [settings]
  )

  return { settings, loading, error, refresh, updateSettings }
}
