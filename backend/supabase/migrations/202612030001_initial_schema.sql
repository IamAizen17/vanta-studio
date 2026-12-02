-- VANTA STUDIO initial backend schema.
-- Apply with Supabase CLI: supabase db push
begin;

create extension if not exists pgcrypto;

do $$ begin
  create type public.app_role as enum ('user', 'admin');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.subscription_status as enum ('inactive', 'trialing', 'active', 'past_due', 'cancelled', 'expired');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.subscription_plan as enum ('free', 'pro');
exception when duplicate_object then null;
end $$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  display_name text,
  avatar_url text,
  role public.app_role not null default 'user',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_display_name_length check (display_name is null or char_length(display_name) between 1 and 80),
  constraint profiles_avatar_url_length check (avatar_url is null or char_length(avatar_url) <= 2048)
);

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  plan public.subscription_plan not null default 'free',
  status public.subscription_status not null default 'inactive',
  provider text,
  provider_customer_id text,
  provider_subscription_id text unique,
  current_period_start timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint subscriptions_provider_length check (provider is null or char_length(provider) <= 40)
);

create table if not exists public.usage_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  event_type text not null,
  quantity bigint not null default 1,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint usage_events_type_length check (char_length(event_type) between 1 and 64),
  constraint usage_events_quantity_positive check (quantity > 0),
  constraint usage_events_metadata_object check (jsonb_typeof(metadata) = 'object')
);

create index if not exists usage_events_user_created_idx
  on public.usage_events(user_id, created_at desc);
create index if not exists usage_events_type_created_idx
  on public.usage_events(event_type, created_at desc);

create table if not exists public.daily_usage (
  user_id uuid not null references public.profiles(id) on delete cascade,
  usage_date date not null default (timezone('utc', now()))::date,
  local_import_bytes bigint not null default 0,
  cloud_exports integer not null default 0,
  ai_jobs integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, usage_date),
  constraint daily_usage_nonnegative check (
    local_import_bytes >= 0 and cloud_exports >= 0 and ai_jobs >= 0
  )
);

create table if not exists public.admin_audit_logs (
  id bigint generated always as identity primary key,
  actor_user_id uuid references public.profiles(id) on delete set null,
  action text not null,
  target_user_id uuid references public.profiles(id) on delete set null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint admin_audit_action_length check (char_length(action) between 1 and 100),
  constraint admin_audit_details_object check (jsonb_typeof(details) = 'object')
);

create index if not exists admin_audit_logs_created_idx
  on public.admin_audit_logs(created_at desc);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

drop trigger if exists subscriptions_set_updated_at on public.subscriptions;
create trigger subscriptions_set_updated_at
before update on public.subscriptions
for each row execute function public.set_updated_at();

drop trigger if exists daily_usage_set_updated_at on public.daily_usage;
create trigger daily_usage_set_updated_at
before update on public.daily_usage
for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, display_name, avatar_url)
  values (
    new.id,
    new.email,
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'name', new.raw_user_meta_data ->> 'full_name', '')), ''),
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'avatar_url', new.raw_user_meta_data ->> 'picture', '')), '')
  )
  on conflict (id) do update
    set email = excluded.email,
        updated_at = now();

  insert into public.subscriptions (user_id, plan, status)
  values (new.id, 'free', 'inactive')
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

insert into public.profiles (id, email, display_name, avatar_url)
select
  u.id,
  u.email,
  nullif(trim(coalesce(u.raw_user_meta_data ->> 'name', u.raw_user_meta_data ->> 'full_name', '')), ''),
  nullif(trim(coalesce(u.raw_user_meta_data ->> 'avatar_url', u.raw_user_meta_data ->> 'picture', '')), '')
from auth.users u
on conflict (id) do update
  set email = excluded.email,
      updated_at = now();

insert into public.subscriptions (user_id, plan, status)
select u.id, 'free', 'inactive'
from auth.users u
on conflict (user_id) do nothing;

create or replace function public.handle_user_email_updated()
returns trigger
language plpgsql
security definer
set search_path = ''
as $
begin
  if new.email is distinct from old.email then
    update public.profiles
    set email = new.email,
        updated_at = now()
    where id = new.id;
  end if;
  return new;
end;
$;

drop trigger if exists on_auth_user_email_updated on auth.users;
create trigger on_auth_user_email_updated
after update of email on auth.users
for each row execute function public.handle_user_email_updated();

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'admin'::public.app_role
  );
$$;

alter table public.profiles enable row level security;
alter table public.subscriptions enable row level security;
alter table public.usage_events enable row level security;
alter table public.daily_usage enable row level security;
alter table public.admin_audit_logs enable row level security;

revoke all on public.profiles from anon, authenticated;
revoke all on public.subscriptions from anon, authenticated;
revoke all on public.usage_events from anon, authenticated;
revoke all on public.daily_usage from anon, authenticated;
revoke all on public.admin_audit_logs from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (display_name, avatar_url) on public.profiles to authenticated;
grant select on public.subscriptions to authenticated;
grant select on public.daily_usage to authenticated;
grant select on public.usage_events to authenticated;
grant select on public.admin_audit_logs to authenticated;

drop policy if exists "Users read own profile" on public.profiles;
create policy "Users read own profile"
on public.profiles for select to authenticated
using ((select auth.uid()) = id or (select public.is_admin()));

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile"
on public.profiles for update to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

drop policy if exists "Users read own subscription" on public.subscriptions;
create policy "Users read own subscription"
on public.subscriptions for select to authenticated
using ((select auth.uid()) = user_id or (select public.is_admin()));

drop policy if exists "Users read own daily usage" on public.daily_usage;
create policy "Users read own daily usage"
on public.daily_usage for select to authenticated
using ((select auth.uid()) = user_id or (select public.is_admin()));

drop policy if exists "Users read own usage events" on public.usage_events;
create policy "Users read own usage events"
on public.usage_events for select to authenticated
using ((select auth.uid()) = user_id or (select public.is_admin()));

drop policy if exists "Admins read audit logs" on public.admin_audit_logs;
create policy "Admins read audit logs"
on public.admin_audit_logs for select to authenticated
using ((select public.is_admin()));

revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

create or replace function public.admin_overview(actor_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $
declare
  result jsonb;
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
    'generated_at', now(),
    'period_days', 30,
    'users', jsonb_build_object(
      'total', (select count(*) from public.profiles),
      'new_last_30_days', (
        select count(*) from public.profiles
        where created_at >= now() - interval '30 days'
      ),
      'users_with_usage_events_last_30_days', (
        select count(distinct user_id) from public.usage_events
        where created_at >= now() - interval '30 days'
      )
    ),
    'subscriptions', jsonb_build_object(
      'active', (
        select count(*) from public.subscriptions
        where status in ('active', 'trialing')
      ),
      'by_plan', coalesce((
        select jsonb_object_agg(plan, total)
        from (
          select plan::text as plan, count(*) as total
          from public.subscriptions
          group by plan
        ) grouped_plans
      ), '{}'::jsonb)
    ),
    'usage_events', jsonb_build_object(
      'total', (
        select count(*) from public.usage_events
        where created_at >= now() - interval '30 days'
      ),
      'by_type', coalesce((
        select jsonb_object_agg(event_type, total)
        from (
          select event_type, count(*) as total
          from public.usage_events
          where created_at >= now() - interval '30 days'
          group by event_type
        ) grouped_events
      ), '{}'::jsonb)
    )
  ) into result;

  return result;
end;
$;

revoke all on function public.admin_overview(uuid) from public, anon, authenticated;
grant execute on function public.admin_overview(uuid) to service_role;

commit;
