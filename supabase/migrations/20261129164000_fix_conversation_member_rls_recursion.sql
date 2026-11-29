-- Break the RLS cycle between conversation_members and conversations.
-- The old INSERT policy queried conversations, whose SELECT policy queried
-- conversation_members again, causing SQLSTATE 42P17 during chat creation.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.is_conversation_creator(p_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversations c
    where c.id = p_conversation_id
      and c.created_by = (select auth.uid())
  );
$$;

revoke all on function private.is_conversation_creator(uuid) from public, anon;
grant execute on function private.is_conversation_creator(uuid) to authenticated;

drop policy if exists conversation_members_insert_creator on public.conversation_members;
create policy conversation_members_insert_creator
on public.conversation_members
for insert
to authenticated
with check (private.is_conversation_creator(conversation_id));
