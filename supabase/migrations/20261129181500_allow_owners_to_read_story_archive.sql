drop policy if exists stories_owner_archive_read on public.stories;
create policy stories_owner_archive_read
on public.stories
for select
to authenticated
using (user_id = (select auth.uid()));
