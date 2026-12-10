-- Taskwell connector: database limits. Paste into the Supabase SQL Editor and
-- run once, BEFORE turning on the OAuth server. Safe to run again.
--
-- An assistant that connects gets a token that acts as the person who approved
-- it. On its own that token could do anything the person can. These policies
-- narrow it. Supabase puts a client_id in a connector's token and never in the
-- token Taskwell itself uses, so nothing changes for the app.

begin;

create or replace function public.is_connector()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce(auth.jwt() ->> 'client_id', '') <> '';
$$;

-- The one setting a connector may know, so that "today" means the right day.
create or replace function public.connector_timezone()
returns text
language sql
security definer
stable
set search_path = ''
as $$
  select timezone from public.user_settings
  where user_id = auth.uid() and public.is_allowed_user();
$$;
revoke execute on function public.connector_timezone() from public, anon;
grant execute on function public.connector_timezone() to authenticated;

-- Settings hold the Google and Outlook tokens: no access at all.
drop policy if exists "connectors: no settings" on public.user_settings;
create policy "connectors: no settings" on public.user_settings as restrictive
  for all using (not (select public.is_connector())) with check (not (select public.is_connector()));

-- Notes are not part of the connector.
drop policy if exists "connectors: no notes" on public.notes;
create policy "connectors: no notes" on public.notes as restrictive
  for all using (not (select public.is_connector())) with check (not (select public.is_connector()));

-- Nor is the list of people who may sign in.
drop policy if exists "connectors: no allowlist" on public.allowed_emails;
create policy "connectors: no allowlist" on public.allowed_emails as restrictive
  for all using (not (select public.is_connector())) with check (not (select public.is_connector()));

-- Tasks: read, add, and edit, but never delete.
drop policy if exists "connectors: no deleting tasks" on public.tasks;
create policy "connectors: no deleting tasks" on public.tasks as restrictive
  for delete using (not (select public.is_connector()));

-- Lists: read only.
drop policy if exists "connectors: no adding lists" on public.lists;
create policy "connectors: no adding lists" on public.lists as restrictive
  for insert with check (not (select public.is_connector()));
drop policy if exists "connectors: no editing lists" on public.lists;
create policy "connectors: no editing lists" on public.lists as restrictive
  for update using (not (select public.is_connector())) with check (not (select public.is_connector()));
drop policy if exists "connectors: no deleting lists" on public.lists;
create policy "connectors: no deleting lists" on public.lists as restrictive
  for delete using (not (select public.is_connector()));

commit;

-- Every table, and the connector limits now on it. Expect 3 on lists, and 1 each
-- on allowed_emails, notes, tasks, and user_settings. A 0 means a connector can
-- use that table as freely as the person can.
select t.tablename,
       count(p.policyname) filter (where p.policyname like 'connectors:%') as connector_limits
from pg_tables t
left join pg_policies p on p.schemaname = t.schemaname and p.tablename = t.tablename
where t.schemaname = 'public'
group by t.tablename order by t.tablename;
