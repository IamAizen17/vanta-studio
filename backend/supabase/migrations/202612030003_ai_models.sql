-- Private AI model catalogue and authenticated R2 download authorization.
begin;

create table if not exists public.ai_models (
  id text primary key,
  display_name text not null,
  feature text not null,
  file_name text not null unique,
  format text not null default 'onnx',
  precision text not null,
  scale_factor integer,
  version text not null default '1',
  storage_bucket text not null,
  storage_key text not null unique,
  size_bytes bigint,
  sha256 text,
  is_available boolean not null default false,
  requires_pro boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint ai_models_id_format check (id ~ '^[a-z0-9][a-z0-9_-]{1,63}$'),
  constraint ai_models_feature check (feature in ('frame_interpolation', 'upscaling')),
  constraint ai_models_format check (format in ('onnx')),
  constraint ai_models_precision check (precision in ('fp16', 'fp32')),
  constraint ai_models_scale_positive check (scale_factor is null or scale_factor between 1 and 16),
  constraint ai_models_size_positive check (size_bytes is null or size_bytes > 0),
  constraint ai_models_sha256_format check (sha256 is null or sha256 ~ '^[a-f0-9]{64}  constraint ai_models_file_name_length check (char_length(file_name) between 1 and 255),
  constraint ai_models_storage_key_length check (char_length(storage_key) between 1 and 512)
);

create table if not exists public.model_download_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  model_id text not null references public.ai_models(id) on delete restrict,
  model_version text not null,
  created_at timestamptz not null default now()
);

create index if not exists model_download_events_user_created_idx
  on public.model_download_events(user_id, created_at desc);
create index if not exists model_download_events_model_created_idx
  on public.model_download_events(model_id, created_at desc);

alter table public.ai_models enable row level security;
alter table public.model_download_events enable row level security;
revoke all on public.ai_models from anon, authenticated;
revoke all on public.model_download_events from anon, authenticated;
grant all on public.ai_models to service_role;
grant all on public.model_download_events to service_role;

insert into public.ai_models (
  id, display_name, feature, file_name, format, precision, scale_factor,
  version, storage_bucket, storage_key, is_available, requires_pro
) values
  (
    'glide_x2_half',
    'GLIDE x2',
    'frame_interpolation',
    'Glide-x2-half.v1.onnx',
    'onnx',
    'fp16',
    2,
    '1',
    'vanta-models',
    'models/frame-interpolation/Glide-x2-half.v1.onnx',
    false,
    false
  ),
  (
    'compact_general_x4',
    'Compact General x4',
    'upscaling',
    'Compact-general-x4.fp32.onnx',
    'onnx',
    'fp32',
    4,
    '1',
    'vanta-models',
    'models/upscaling/Compact-general-x4.fp32.onnx',
    false,
    false
  )
on conflict (id) do update set
  display_name = excluded.display_name,
  feature = excluded.feature,
  file_name = excluded.file_name,
  format = excluded.format,
  precision = excluded.precision,
  scale_factor = excluded.scale_factor,
  version = excluded.version,
  storage_bucket = excluded.storage_bucket,
  storage_key = excluded.storage_key,
  updated_at = now();

create or replace function public.authorize_model_download(
  actor_id uuid,
  requested_model_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  selected_model public.ai_models%rowtype;
  has_pro_access boolean;
begin
  if actor_id is null or not exists (
    select 1 from public.profiles p where p.id = actor_id
  ) then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  select * into selected_model
  from public.ai_models
  where id = requested_model_id
    and is_available = true;

  if not found then
    raise exception 'Model unavailable' using errcode = 'P0002';
  end if;

  if selected_model.requires_pro then
    select exists (
      select 1
      from public.subscriptions s
      where s.user_id = actor_id
        and s.plan = 'pro'::public.subscription_plan
        and s.status in ('active'::public.subscription_status, 'trialing'::public.subscription_status)
        and (s.current_period_end is null or s.current_period_end > now())
    ) into has_pro_access;

    if not has_pro_access then
      raise exception 'Pro subscription required' using errcode = '42501';
    end if;
  end if;

  insert into public.model_download_events (user_id, model_id, model_version)
  values (actor_id, selected_model.id, selected_model.version);

  return jsonb_build_object(
    'id', selected_model.id,
    'file_name', selected_model.file_name,
    'storage_bucket', selected_model.storage_bucket,
    'storage_key', selected_model.storage_key,
    'version', selected_model.version,
    'size_bytes', selected_model.size_bytes,
    'sha256', selected_model.sha256,
    'format', selected_model.format,
    'precision', selected_model.precision
  );
end;
$$;

revoke all on function public.authorize_model_download(uuid, text) from public, anon, authenticated;
grant execute on function public.authorize_model_download(uuid, text) to service_role;

commit;
),
  constraint ai_models_file_name_length check (char_length(file_name) between 1 and 255),
  constraint ai_models_storage_key_length check (char_length(storage_key) between 1 and 512)
);

create table if not exists public.model_download_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  model_id text not null references public.ai_models(id) on delete restrict,
  model_version text not null,
  created_at timestamptz not null default now()
);

create index if not exists model_download_events_user_created_idx
  on public.model_download_events(user_id, created_at desc);
create index if not exists model_download_events_model_created_idx
  on public.model_download_events(model_id, created_at desc);

alter table public.ai_models enable row level security;
alter table public.model_download_events enable row level security;
revoke all on public.ai_models from anon, authenticated;
revoke all on public.model_download_events from anon, authenticated;
grant all on public.ai_models to service_role;
grant all on public.model_download_events to service_role;

insert into public.ai_models (
  id, display_name, feature, file_name, format, precision, scale_factor,
  version, storage_bucket, storage_key, is_available, requires_pro
) values
  (
    'glide_x2_half',
    'GLIDE x2',
    'frame_interpolation',
    'Glide-x2-half.v1.onnx',
    'onnx',
    'fp16',
    2,
    '1',
    'vanta-models',
    'models/frame-interpolation/Glide-x2-half.v1.onnx',
    false,
    false
  ),
  (
    'compact_general_x4',
    'Compact General x4',
    'upscaling',
    'Compact-general-x4.fp32.onnx',
    'onnx',
    'fp32',
    4,
    '1',
    'vanta-models',
    'models/upscaling/Compact-general-x4.fp32.onnx',
    false,
    false
  )
on conflict (id) do update set
  display_name = excluded.display_name,
  feature = excluded.feature,
  file_name = excluded.file_name,
  format = excluded.format,
  precision = excluded.precision,
  scale_factor = excluded.scale_factor,
  version = excluded.version,
  storage_bucket = excluded.storage_bucket,
  storage_key = excluded.storage_key,
  updated_at = now();

create or replace function public.authorize_model_download(
  actor_id uuid,
  requested_model_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  selected_model public.ai_models%rowtype;
  has_pro_access boolean;
begin
  if actor_id is null or not exists (
    select 1 from public.profiles p where p.id = actor_id
  ) then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  select * into selected_model
  from public.ai_models
  where id = requested_model_id
    and is_available = true;

  if not found then
    raise exception 'Model unavailable' using errcode = 'P0002';
  end if;

  if selected_model.requires_pro then
    select exists (
      select 1
      from public.subscriptions s
      where s.user_id = actor_id
        and s.plan = 'pro'::public.subscription_plan
        and s.status in ('active'::public.subscription_status, 'trialing'::public.subscription_status)
        and (s.current_period_end is null or s.current_period_end > now())
    ) into has_pro_access;

    if not has_pro_access then
      raise exception 'Pro subscription required' using errcode = '42501';
    end if;
  end if;

  insert into public.model_download_events (user_id, model_id, model_version)
  values (actor_id, selected_model.id, selected_model.version);

  return jsonb_build_object(
    'id', selected_model.id,
    'file_name', selected_model.file_name,
    'storage_bucket', selected_model.storage_bucket,
    'storage_key', selected_model.storage_key,
    'version', selected_model.version,
    'size_bytes', selected_model.size_bytes,
    'sha256', selected_model.sha256,
    'format', selected_model.format,
    'precision', selected_model.precision
  );
end;
$$;

revoke all on function public.authorize_model_download(uuid, text) from public, anon, authenticated;
grant execute on function public.authorize_model_download(uuid, text) to service_role;

commit;
),
  constraint ai_models_file_name_length check (char_length(file_name) between 1 and 255),
  constraint ai_models_storage_key_length check (char_length(storage_key) between 1 and 512)
);

create table if not exists public.model_download_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  model_id text not null references public.ai_models(id) on delete restrict,
  model_version text not null,
  created_at timestamptz not null default now()
);

create index if not exists model_download_events_user_created_idx
  on public.model_download_events(user_id, created_at desc);
create index if not exists model_download_events_model_created_idx
  on public.model_download_events(model_id, created_at desc);

alter table public.ai_models enable row level security;
alter table public.model_download_events enable row level security;
revoke all on public.ai_models from anon, authenticated;
revoke all on public.model_download_events from anon, authenticated;
grant all on public.ai_models to service_role;
grant all on public.model_download_events to service_role;

insert into public.ai_models (
  id, display_name, feature, file_name, format, precision, scale_factor,
  version, storage_bucket, storage_key, is_available, requires_pro
) values
  (
    'glide_x2_half',
    'GLIDE x2',
    'frame_interpolation',
    'Glide-x2-half.v1.onnx',
    'onnx',
    'fp16',
    2,
    '1',
    'vanta-models',
    'models/frame-interpolation/Glide-x2-half.v1.onnx',
    false,
    false
  ),
  (
    'compact_general_x4',
    'Compact General x4',
    'upscaling',
    'Compact-general-x4.fp32.onnx',
    'onnx',
    'fp32',
    4,
    '1',
    'vanta-models',
    'models/upscaling/Compact-general-x4.fp32.onnx',
    false,
    false
  )
on conflict (id) do update set
  display_name = excluded.display_name,
  feature = excluded.feature,
  file_name = excluded.file_name,
  format = excluded.format,
  precision = excluded.precision,
  scale_factor = excluded.scale_factor,
  version = excluded.version,
  storage_bucket = excluded.storage_bucket,
  storage_key = excluded.storage_key,
  updated_at = now();

create or replace function public.authorize_model_download(
  actor_id uuid,
  requested_model_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  selected_model public.ai_models%rowtype;
  has_pro_access boolean;
begin
  if actor_id is null or not exists (
    select 1 from public.profiles p where p.id = actor_id
  ) then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  select * into selected_model
  from public.ai_models
  where id = requested_model_id
    and is_available = true;

  if not found then
    raise exception 'Model unavailable' using errcode = 'P0002';
  end if;

  if selected_model.requires_pro then
    select exists (
      select 1
      from public.subscriptions s
      where s.user_id = actor_id
        and s.plan = 'pro'::public.subscription_plan
        and s.status in ('active'::public.subscription_status, 'trialing'::public.subscription_status)
        and (s.current_period_end is null or s.current_period_end > now())
    ) into has_pro_access;

    if not has_pro_access then
      raise exception 'Pro subscription required' using errcode = '42501';
    end if;
  end if;

  insert into public.model_download_events (user_id, model_id, model_version)
  values (actor_id, selected_model.id, selected_model.version);

  return jsonb_build_object(
    'id', selected_model.id,
    'file_name', selected_model.file_name,
    'storage_bucket', selected_model.storage_bucket,
    'storage_key', selected_model.storage_key,
    'version', selected_model.version,
    'size_bytes', selected_model.size_bytes,
    'sha256', selected_model.sha256,
    'format', selected_model.format,
    'precision', selected_model.precision
  );
end;
$$;

revoke all on function public.authorize_model_download(uuid, text) from public, anon, authenticated;
grant execute on function public.authorize_model_download(uuid, text) to service_role;

commit;
),
  constraint ai_models_file_name_length check (char_length(file_name) between 1 and 255),
  constraint ai_models_storage_key_length check (char_length(storage_key) between 1 and 512)
);

create table if not exists public.model_download_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  model_id text not null references public.ai_models(id) on delete restrict,
  model_version text not null,
  created_at timestamptz not null default now()
);

create index if not exists model_download_events_user_created_idx
  on public.model_download_events(user_id, created_at desc);
create index if not exists model_download_events_model_created_idx
  on public.model_download_events(model_id, created_at desc);

alter table public.ai_models enable row level security;
alter table public.model_download_events enable row level security;
revoke all on public.ai_models from anon, authenticated;
revoke all on public.model_download_events from anon, authenticated;
grant all on public.ai_models to service_role;
grant all on public.model_download_events to service_role;

insert into public.ai_models (
  id, display_name, feature, file_name, format, precision, scale_factor,
  version, storage_bucket, storage_key, is_available, requires_pro
) values
  (
    'glide_x2_half',
    'GLIDE x2',
    'frame_interpolation',
    'Glide-x2-half.v1.onnx',
    'onnx',
    'fp16',
    2,
    '1',
    'vanta-models',
    'models/frame-interpolation/Glide-x2-half.v1.onnx',
    false,
    false
  ),
  (
    'compact_general_x4',
    'Compact General x4',
    'upscaling',
    'Compact-general-x4.fp32.onnx',
    'onnx',
    'fp32',
    4,
    '1',
    'vanta-models',
    'models/upscaling/Compact-general-x4.fp32.onnx',
    false,
    false
  )
on conflict (id) do update set
  display_name = excluded.display_name,
  feature = excluded.feature,
  file_name = excluded.file_name,
  format = excluded.format,
  precision = excluded.precision,
  scale_factor = excluded.scale_factor,
  version = excluded.version,
  storage_bucket = excluded.storage_bucket,
  storage_key = excluded.storage_key,
  updated_at = now();

create or replace function public.authorize_model_download(
  actor_id uuid,
  requested_model_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  selected_model public.ai_models%rowtype;
  has_pro_access boolean;
begin
  if actor_id is null or not exists (
    select 1 from public.profiles p where p.id = actor_id
  ) then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  select * into selected_model
  from public.ai_models
  where id = requested_model_id
    and is_available = true;

  if not found then
    raise exception 'Model unavailable' using errcode = 'P0002';
  end if;

  if selected_model.requires_pro then
    select exists (
      select 1
      from public.subscriptions s
      where s.user_id = actor_id
        and s.plan = 'pro'::public.subscription_plan
        and s.status in ('active'::public.subscription_status, 'trialing'::public.subscription_status)
        and (s.current_period_end is null or s.current_period_end > now())
    ) into has_pro_access;

    if not has_pro_access then
      raise exception 'Pro subscription required' using errcode = '42501';
    end if;
  end if;

  insert into public.model_download_events (user_id, model_id, model_version)
  values (actor_id, selected_model.id, selected_model.version);

  return jsonb_build_object(
    'id', selected_model.id,
    'file_name', selected_model.file_name,
    'storage_bucket', selected_model.storage_bucket,
    'storage_key', selected_model.storage_key,
    'version', selected_model.version,
    'size_bytes', selected_model.size_bytes,
    'sha256', selected_model.sha256,
    'format', selected_model.format,
    'precision', selected_model.precision
  );
end;
$$;

revoke all on function public.authorize_model_download(uuid, text) from public, anon, authenticated;
grant execute on function public.authorize_model_download(uuid, text) to service_role;

commit;
