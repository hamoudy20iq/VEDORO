alter table public.posts
  add column if not exists is_pinned boolean not null default false;

create index if not exists posts_author_pinned_created_idx
  on public.posts (author_id, is_pinned desc, created_at desc);

create or replace function public.set_post_pinned(p_post_id uuid, p_is_pinned boolean)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_author uuid;
  v_current boolean;
  v_count integer;
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text, 0));
  select author_id, is_pinned into v_author, v_current
    from public.posts where id = p_post_id for update;
  if not found or v_author <> v_uid then
    raise exception 'Post not found or not owned by current user' using errcode = '42501';
  end if;
  if p_is_pinned and not coalesce(v_current, false) then
    select count(*) into v_count from public.posts
      where author_id = v_uid and is_pinned = true;
    if v_count >= 3 then
      raise exception 'You can pin at most three posts' using errcode = 'P0001';
    end if;
  end if;
  update public.posts set is_pinned = p_is_pinned
    where id = p_post_id and author_id = v_uid;
end;
$$;

revoke all on function public.set_post_pinned(uuid, boolean) from public;
revoke all on function public.set_post_pinned(uuid, boolean) from anon;
grant execute on function public.set_post_pinned(uuid, boolean) to authenticated;
