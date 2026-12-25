'use client'

import { useEffect, useState } from 'react'
import { isMissingSchema } from '@/lib/blackboard/use-work-items'
import { supabase } from '@/lib/supabase'

export interface MuesliNote {
  id: string
  title: string
  /** Model output from a transcript: render as text, never as HTML. */
  notes_markdown: string
  updated_at: string
}

export interface SessionMuesliNotes {
  /** Newest first. Empty while loading, and before the migration is applied. */
  notes: MuesliNote[]
  error: string | null
}

/** What Muesli published for one session, read with the browser client (RLS applies). */
export function useSessionMuesliNotes(sessionUid: string): SessionMuesliNotes {
  const [state, setState] = useState<SessionMuesliNotes & { uid: string }>({ uid: sessionUid, notes: [], error: null })

  useEffect(() => {
    let cancelled = false
    void supabase
      .from('muesli_notes')
      .select('id, title, notes_markdown, updated_at')
      .eq('session_uid', sessionUid)
      .order('updated_at', { ascending: false })
      .then(({ data, error }) => {
        if (cancelled) return
        setState({
          uid: sessionUid,
          notes: (data ?? []) as MuesliNote[],
          error: error && !isMissingSchema(error) ? error.message : null,
        })
      })
    return () => {
      cancelled = true
    }
  }, [sessionUid])

  // Never show one session's notes while the next one's are loading.
  return state.uid === sessionUid ? state : { notes: [], error: null }
}
