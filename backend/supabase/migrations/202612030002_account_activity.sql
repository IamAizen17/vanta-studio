-- VANTA STUDIO account activity and administrative audit read APIs.
begin;

alter table public.usage_events
  add column if not exists event_date date not null default (timezone('utc', now()))::date;

create unique index if not exists usage_events_daily_app_activity_idx
  on public.usage_events(user_id, event_date)
  where event_type = 'app_active';

create or replace function public.record_app_activity(actor_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  inserted_count integer;
  activity_date date := (timezone('utc', now()))::date;
begin
  if not exists (
    select 1 from public.profiles p where p.id = actor_id
  ) then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  insert into public.usage_events (
    user_id,
    event_type,
    quantity,
    metadata,
    event_date
  )
  values (
    actor_id,
    'app_active',
    1,
    '{}'::jsonb,
    activity_date
  )
  on conflict (user_id, event_date)
    where event_type = 'app_active'
  do nothing;

  get diagnostics inserted_count = row_count;

  return jsonb_build_object(
    'event_date', activity_date,
    'recorded', inserted_count = 1
  );
end;
$$;

revoke all on function public.record_app_activity(uuid) from public, anon, authenticated;
grant execute on function public.record_app_activity(uuid) to service_role;

create or replace function public.admin_audit_page(
  actor_id uuid,
  page_size integer default 50,
  page_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  result jsonb;
  safe_page_size integer := least(greatest(coalesce(page_size, 50), 1), 100);
  safe_page_offset integer := least(greatest(coalesce(page_offset, 0), 0), 10000);
begin
  if not exists (
    select 1
    from public.profiles p
    where p.id = actor_id
      and p.role = 'admin'::public.app_role
  ) then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'items', coalesce((
      select jsonb_agg(to_jsonb(audit_row) order by audit_row.created_at desc, audit_row.id desc)
      from (
        select id, actor_user_id, action, target_user_id, details, created_at
        from public.admin_audit_logs
        order by created_at desc, id desc
        limit safe_page_size
        offset safe_page_offset
      ) audit_row
    ), '[]'::jsonb),
    'total', (select count(*) from public.admin_audit_logs),
    'limit', safe_page_size,
    'offset', safe_page_offset
  ) into result;

  return result;
end;
$$;

revoke all on function public.admin_audit_page(uuid, integer, integer) from public, anon, authenticated;
grant execute on function public.admin_audit_page(uuid, integer, integer) to service_role;

commit;
