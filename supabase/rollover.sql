-- Overdue tasks move to today and remember when they were first due.
-- Run once in the Supabase SQL Editor. Safe to run again. It changes no tasks
-- itself; each person's overdue tasks move the next time they open Taskwell.

begin;

alter table public.tasks add column if not exists original_due_date date;

-- Moves unfinished tasks whose day has passed to p_today, in one step, and
-- keeps the date each was first due. Runs as the caller, so it only ever
-- reaches that person's own tasks. The date check is there for a device whose
-- clock is badly wrong, which could otherwise move every task.
create or replace function public.roll_over_tasks(p_today date)
returns table (id uuid, due_date date, week_assigned date, original_due_date date)
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if p_today is null or p_today not between current_date - 1 and current_date + 1 then
    raise exception 'That date is not today. Check the clock on this device.';
  end if;
  return query
  update public.tasks t set
    original_due_date = case when t.due_date < p_today
      then coalesce(t.original_due_date, t.due_date) else t.original_due_date end,
    due_date = case when t.due_date < p_today
      then greatest(p_today, t.week_assigned) else t.due_date end,
    week_assigned = greatest(p_today, t.week_assigned)
  where t.user_id = auth.uid() and t.completed is not true
    and (t.due_date < p_today or t.week_assigned < p_today)
  returning t.id, t.due_date, t.week_assigned, t.original_due_date;
end;
$$;
revoke execute on function public.roll_over_tasks(date) from public, anon;
grant execute on function public.roll_over_tasks(date) to authenticated;

-- Let the app see the new column and function right away.
notify pgrst, 'reload schema';

commit;
