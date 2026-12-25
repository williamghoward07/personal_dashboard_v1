-- Lecture notes published by Muesli (a separate recording app) through
-- /api/muesli/notes, shown on /lectures/session. The timetable is never
-- stored, so session_uid is the ICS UID and the module/title/start columns
-- are a snapshot of the session at publish time.

create table if not exists public.muesli_notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  recording_id text not null,
  session_uid text not null,
  -- Snapshot, so a session that leaves the feed is still explainable.
  module_code text,
  session_title text not null default '',
  starts_at timestamptz,
  title text not null,
  notes_markdown text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint muesli_notes_user_recording_key unique (user_id, recording_id)
);

create index if not exists muesli_notes_user_session_idx
  on public.muesli_notes (user_id, session_uid);

alter table public.muesli_notes enable row level security;

drop policy if exists "muesli_notes_select_own" on public.muesli_notes;
create policy "muesli_notes_select_own" on public.muesli_notes
  for select to authenticated using (user_id = auth.uid());

drop policy if exists "muesli_notes_insert_own" on public.muesli_notes;
create policy "muesli_notes_insert_own" on public.muesli_notes
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists "muesli_notes_update_own" on public.muesli_notes;
create policy "muesli_notes_update_own" on public.muesli_notes
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "muesli_notes_delete_own" on public.muesli_notes;
create policy "muesli_notes_delete_own" on public.muesli_notes
  for delete to authenticated using (user_id = auth.uid());

revoke all on public.muesli_notes from anon;
grant select, insert, update, delete on public.muesli_notes to authenticated;
-- The token routes use the service-role client, which still needs a grant.
grant select, insert, update, delete on public.muesli_notes to service_role;
