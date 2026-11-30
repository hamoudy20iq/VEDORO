-- VEDORO Phase 4: verification workflow, admin review, safety reporting and push-token registry.
-- All SECURITY DEFINER helpers live in the non-exposed private schema.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create table if not exists public.app_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.app_admins enable row level security;
drop policy if exists app_admins_read_self on public.app_admins;
create policy app_admins_read_self on public.app_admins
  for select to authenticated using (user_id = (select auth.uid()));

create or replace function private.is_vedoro_admin()
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.app_admins a where a.user_id = (select auth.uid())); $$;
revoke all on function private.is_vedoro_admin() from public, anon;
grant execute on function private.is_vedoro_admin() to authenticated;

alter table public.profiles
  add column if not exists is_verified boolean not null default false,
  add column if not exists verification_status text not null default 'not_applied';
alter table public.profiles alter column verification_status set default 'not_applied';

create table if not exists public.verification_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  follower_count integer not null default 0 check (follower_count >= 0),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null,
  review_note text
);
create index if not exists verification_requests_status_created_idx on public.verification_requests(status, created_at desc);
create unique index if not exists verification_requests_one_pending_per_user on public.verification_requests(user_id) where status = 'pending';
alter table public.verification_requests enable row level security;
grant select, insert on public.verification_requests to authenticated;
drop policy if exists verification_requests_read_owner_or_admin on public.verification_requests;
create policy verification_requests_read_owner_or_admin on public.verification_requests
  for select to authenticated using (user_id = (select auth.uid()) or (select private.is_vedoro_admin()));
drop policy if exists verification_requests_insert_owner on public.verification_requests;
create policy verification_requests_insert_owner on public.verification_requests
  for insert to authenticated with check (user_id = (select auth.uid()) and status = 'pending');

create or replace function private.count_my_followers()
returns bigint language sql stable security definer set search_path = ''
as $$ select count(*) from public.follows f where f.followed_id = (select auth.uid()); $$;
revoke all on function private.count_my_followers() from public, anon;
grant execute on function private.count_my_followers() to authenticated;

create or replace function public.request_vedoro_verification()
returns uuid language plpgsql set search_path = ''
as $$
declare v_user uuid := auth.uid(); v_followers bigint; v_request_id uuid;
begin
  if v_user is null then raise exception 'authentication_required'; end if;
  if exists (select 1 from public.profiles p where p.id = v_user and p.is_verified) then raise exception 'already_verified'; end if;
  v_followers := private.count_my_followers();
  if v_followers < 100000 then raise exception '100000_followers_required'; end if;
  insert into public.verification_requests(user_id, follower_count) values (v_user, v_followers::integer) returning id into v_request_id;
  update public.profiles set verification_status = 'pending' where id = v_user;
  return v_request_id;
exception when unique_violation then raise exception 'verification_request_already_pending';
end;
$$;
revoke all on function public.request_vedoro_verification() from public, anon;
grant execute on function public.request_vedoro_verification() to authenticated;

create or replace function private.review_vedoro_verification(p_request_id uuid, p_approved boolean, p_note text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_user uuid;
begin
  if auth.uid() is null or not private.is_vedoro_admin() then raise exception 'admin_only'; end if;
  select user_id into v_user from public.verification_requests where id = p_request_id and status = 'pending' for update;
  if v_user is null then raise exception 'request_not_pending'; end if;
  update public.verification_requests set status = case when p_approved then 'approved' else 'rejected' end,
    reviewed_at = now(), reviewed_by = auth.uid(), review_note = left(coalesce(p_note,''), 1000) where id = p_request_id;
  update public.profiles set is_verified = p_approved,
    verification_status = case when p_approved then 'approved' else 'rejected' end where id = v_user;
  insert into public.notifications(recipient_id, type, message, is_read)
    values (v_user, 'security', case when p_approved then 'تم توثيق حسابك في VEDORO 💎' else 'تمت مراجعة طلب التوثيق.' end, false);
end;
$$;
revoke all on function private.review_vedoro_verification(uuid, boolean, text) from public, anon;
grant execute on function private.review_vedoro_verification(uuid, boolean, text) to authenticated;

create or replace function public.admin_review_verification(p_request_id uuid, p_approved boolean, p_note text default null)
returns void language sql set search_path = ''
as $$ select private.review_vedoro_verification(p_request_id, p_approved, p_note); $$;
revoke all on function public.admin_review_verification(uuid, boolean, text) from public, anon;
grant execute on function public.admin_review_verification(uuid, boolean, text) to authenticated;

alter table public.content_reports
  add column if not exists status text not null default 'pending',
  add column if not exists reviewed_at timestamptz,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists admin_note text;
alter table public.profile_reports
  add column if not exists status text not null default 'pending',
  add column if not exists reviewed_at timestamptz,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists admin_note text;
create index if not exists content_reports_status_created_idx on public.content_reports(status, created_at desc);
create index if not exists profile_reports_status_created_idx on public.profile_reports(status, created_at desc);
alter table public.content_reports enable row level security;
alter table public.profile_reports enable row level security;
drop policy if exists content_reports_admin_read on public.content_reports;
create policy content_reports_admin_read on public.content_reports for select to authenticated
  using ((select private.is_vedoro_admin()) or reporter_id = (select auth.uid()));
drop policy if exists content_reports_admin_update on public.content_reports;
create policy content_reports_admin_update on public.content_reports for update to authenticated
  using ((select private.is_vedoro_admin())) with check ((select private.is_vedoro_admin()));
drop policy if exists profile_reports_admin_read on public.profile_reports;
create policy profile_reports_admin_read on public.profile_reports for select to authenticated
  using ((select private.is_vedoro_admin()) or reporter_id = (select auth.uid()));
drop policy if exists profile_reports_admin_update on public.profile_reports;
create policy profile_reports_admin_update on public.profile_reports for update to authenticated
  using ((select private.is_vedoro_admin())) with check ((select private.is_vedoro_admin()));

create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  device_id text not null,
  platform text not null check (platform in ('android','ios')),
  push_token text not null,
  updated_at timestamptz not null default now(),
  unique(user_id, device_id), unique(push_token)
);
create index if not exists device_push_tokens_user_idx on public.device_push_tokens(user_id);
alter table public.device_push_tokens enable row level security;
grant select, insert, update, delete on public.device_push_tokens to authenticated;
drop policy if exists device_push_tokens_owner_select on public.device_push_tokens;
create policy device_push_tokens_owner_select on public.device_push_tokens for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists device_push_tokens_owner_insert on public.device_push_tokens;
create policy device_push_tokens_owner_insert on public.device_push_tokens for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists device_push_tokens_owner_update on public.device_push_tokens;
create policy device_push_tokens_owner_update on public.device_push_tokens for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists device_push_tokens_owner_delete on public.device_push_tokens;
create policy device_push_tokens_owner_delete on public.device_push_tokens for delete to authenticated using (user_id = (select auth.uid()));

create or replace function public.upsert_my_push_token(p_device_id text, p_platform text, p_push_token text)
returns void language plpgsql set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'authentication_required'; end if;
  if length(coalesce(p_device_id,'')) < 16 or length(p_device_id) > 128 then raise exception 'invalid_device_id'; end if;
  if p_platform not in ('android','ios') then raise exception 'invalid_platform'; end if;
  if length(coalesce(p_push_token,'')) < 20 or length(p_push_token) > 4096 then raise exception 'invalid_push_token'; end if;
  insert into public.device_push_tokens(user_id, device_id, platform, push_token, updated_at)
    values (auth.uid(), p_device_id, p_platform, p_push_token, now())
  on conflict (user_id, device_id) do update set platform = excluded.platform, push_token = excluded.push_token, updated_at = now();
end;
$$;
revoke all on function public.upsert_my_push_token(text,text,text) from public, anon;
grant execute on function public.upsert_my_push_token(text,text,text) to authenticated;

create or replace function public.remove_my_push_token(p_device_id text)
returns void language sql set search_path = ''
as $$ delete from public.device_push_tokens where user_id = (select auth.uid()) and device_id = p_device_id; $$;
revoke all on function public.remove_my_push_token(text) from public, anon;
grant execute on function public.remove_my_push_token(text) to authenticated;
