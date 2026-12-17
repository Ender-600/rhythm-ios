-- Optional Supabase upgrade for the existing public.tasks table.
-- NULL means a legacy client did not report the type or movement permission.
-- No title-based backfill and no changes to existing access policies.
begin;
alter table public.tasks
    add column if not exists item_type text check (item_type in ('task', 'event')),
    add column if not exists move_policy text check (move_policy in ('fixed', 'proposeOnly', 'automatic'));
do $$
begin
    if not exists (
        select 1 from pg_constraint
        where conrelid = 'public.tasks'::regclass and conname = 'rhythm_event_movement'
    ) then
        alter table public.tasks add constraint rhythm_event_movement
            check (item_type is distinct from 'event' or move_policy is distinct from 'automatic');
    end if;
end;
$$;
notify pgrst, 'reload schema';
commit;
