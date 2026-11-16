-- user_settings.home_layout_phone: the phone Home arrangement, kept apart
-- from home_layout (the desktop one) so arranging Home on one device type
-- never moves widgets on the other.
--
-- Same shape as home_layout: [{ id, span, hidden }] in render order, where
-- span is 1 (half width) or 2 (full width) on the phone's 2-column grid.
-- Null means "never arranged on a phone": the app derives a layout from the
-- desktop order (lib/home/phone-layout.ts) until the first phone edit saves
-- one here.
--
-- Re-runnable: `add column if not exists`. Until this is applied, the app
-- reads settings without the column and phone edits fail to save.
alter table public.user_settings
  add column if not exists home_layout_phone jsonb;
