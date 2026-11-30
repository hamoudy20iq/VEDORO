-- Extend the Phase 4 admin review queue to story reports as well.
alter table public.story_reports
  add column if not exists status text not null default 'pending',
  add column if not exists reviewed_at timestamptz,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists admin_note text;
create index if not exists story_reports_status_created_idx
  on public.story_reports(status, created_at desc);
alter table public.story_reports enable row level security;
drop policy if exists story_reports_admin_read on public.story_reports;
create policy story_reports_admin_read on public.story_reports
  for select to authenticated
  using ((select private.is_vedoro_admin()) or reporter_id = (select auth.uid()));
drop policy if exists story_reports_admin_update on public.story_reports;
create policy story_reports_admin_update on public.story_reports
  for update to authenticated
  using ((select private.is_vedoro_admin()))
  with check ((select private.is_vedoro_admin()));
