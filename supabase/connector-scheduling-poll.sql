-- Taskwell connector: keep it out of the Scheduling poll app, then check that
-- every limit works. Only for the project both apps share. Run it after
-- connector-setup.sql. Safe to run again. Run it again if the Scheduling poll's
-- install_all.sql or 003_google_auth.sql is ever re-run, since they put the
-- original function back.

-- Everything an organizer can do is decided by this function. A connector now
-- counts as not signed in there. Signing in to the poll itself is unchanged.
create or replace function public.current_email()
returns text
language sql stable security definer set search_path = public as $$
  select case when public.is_connector() then null
              else lower(nullif(coalesce(auth.jwt() ->> 'email', ''), '')) end;
$$;

-- The check acts as a connector, tries what should be refused, and undoes
-- everything it did. It only tries to delete a test task it made itself.
do $$
declare
  uid uuid; mail text; lid uuid; tid uuid; n int; problems text := '';
begin
  select l.user_id, u.email, (array_agg(l.id))[1] into uid, mail, lid
  from public.lists l
  join auth.users u on u.id = l.user_id
  join public.allowed_emails a on lower(a.email) = lower(u.email)
  join public.user_settings s on s.user_id = l.user_id
  group by l.user_id, u.email order by count(*) desc limit 1;
  if uid is null then raise exception 'Could not run the check: no one has any lists yet.'; end if;

  begin
    perform set_config('role', 'authenticated', true);

    -- As the app: everything should still work.
    perform set_config('request.jwt.claims',
      json_build_object('sub', uid, 'email', mail, 'role', 'authenticated')::text, true);
    select count(*) into n from public.user_settings;
    if n <> 1 then problems := problems || ' Taskwell cannot read its settings.'; end if;
    if public.current_email() is null then problems := problems || ' The Scheduling poll cannot see who is signed in.'; end if;

    -- As a connector.
    perform set_config('request.jwt.claims',
      json_build_object('sub', uid, 'email', mail, 'role', 'authenticated', 'client_id', 'check')::text, true);
    perform public.connector_timezone();
    select count(*) into n from public.lists;
    if n = 0 then problems := problems || ' A connector cannot see lists.'; end if;
    select count(*) into n from public.user_settings;
    if n <> 0 then problems := problems || ' A connector can read settings.'; end if;
    select count(*) into n from public.notes;
    if n <> 0 then problems := problems || ' A connector can read notes.'; end if;
    select count(*) into n from public.allowed_emails;
    if n <> 0 then problems := problems || ' A connector can read the allowlist.'; end if;
    insert into public.tasks (user_id, list_id, title) values (uid, lid, 'Connector check') returning id into tid;
    update public.tasks set title = 'Connector check 2' where id = tid;
    get diagnostics n = row_count;
    if n <> 1 then problems := problems || ' A connector cannot edit tasks.'; end if;
    delete from public.tasks where id = tid;
    get diagnostics n = row_count;
    if n <> 0 then problems := problems || ' A connector can delete tasks.'; end if;
    update public.lists set name = name where id = lid;
    get diagnostics n = row_count;
    if n <> 0 then problems := problems || ' A connector can edit lists.'; end if;
    if public.current_email() is not null then problems := problems || ' A connector can act in the Scheduling poll.'; end if;

    raise exception 'undo' using errcode = 'TW001';
  exception when sqlstate 'TW001' then null;
  end;

  if problems <> '' then raise exception 'Limits not working:%', problems; end if;
end $$;

select 'All connector limits are working' as result;
