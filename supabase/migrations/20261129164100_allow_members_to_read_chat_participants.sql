-- Allow participants to see the other members of conversations they belong to.
-- This is required for direct-chat reuse, presence, call participants, and moderation actions.
-- The SECURITY DEFINER helper avoids self-referencing RLS recursion.

create or replace function private.is_conversation_member(p_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversation_members cm
    where cm.conversation_id = p_conversation_id
      and cm.user_id = (select auth.uid())
  );
$$;

revoke all on function private.is_conversation_member(uuid) from public, anon;
grant execute on function private.is_conversation_member(uuid) to authenticated;

drop policy if exists conversation_members_read_self on public.conversation_members;
drop policy if exists conversation_members_read_own_conversations on public.conversation_members;
create policy conversation_members_read_own_conversations
on public.conversation_members
for select
to authenticated
using (
  user_id = (select auth.uid())
  or private.is_conversation_member(conversation_id)
);
