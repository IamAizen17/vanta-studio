-- Model tiers, one-time Special access, admin bypass and signed-license claims.
begin;

alter table public.ai_models
  add column if not exists access_tier text not null default 'free',
  add column if not exists runtime_engine text not null default 'pending_conversion';

alter table public.ai_models
  drop constraint if exists ai_models_format,
  drop constraint if exists ai_models_feature,
  drop constraint if exists ai_models_precision,
  add constraint ai_models_format check (format in ('onnx', 'pytorch', 'safetensors')),
  add constraint ai_models_feature check (feature in (
    'frame_interpolation', 'upscaling', 'segmentation', 'scene_detection'
  )),
  add constraint ai_models_precision check (precision in ('fp16', 'fp32', 'mixed', 'unknown')),
  add constraint ai_models_access_tier check (access_tier in ('free', 'pro', 'special')),
  add constraint ai_models_runtime_engine check (runtime_engine in (
    'pending_conversion', 'coreml', 'onnxruntime'
  )),
  add constraint ai_models_publishable_runtime check (
    not is_available or runtime_engine <> 'pending_conversion'
  );

create table if not exists public.special_model_entitlements (
  user_id uuid not null references public.profiles(id) on delete cascade,
  model_id text not null references public.ai_models(id) on delete restrict,
  granted_at timestamptz not null default now(),
  granted_by uuid references public.profiles(id) on delete set null,
  revoked_at timestamptz,
  revocation_reason text,
  primary key (user_id, model_id),
  constraint special_model_revocation_reason_length
    check (revocation_reason is null or char_length(revocation_reason) <= 200)
);

alter table public.special_model_entitlements enable row level security;
revoke all on public.special_model_entitlements from anon, authenticated;
grant all on public.special_model_entitlements to service_role;

-- Catalogue metadata only. Binaries remain unavailable until converted, uploaded and hashed.
insert into public.ai_models (
  id, display_name, feature, file_name, format, precision, scale_factor,
  version, storage_bucket, storage_key, is_available, requires_pro, access_tier, runtime_engine
) values
  ('realesrgan_anime_v3', 'Real-ESRGAN Anime Video V3', 'upscaling',
   'realesr-animevideov3.pth', 'pytorch', 'fp32', 4, '1', 'vanta-models',
   'source/upscaling/realesr-animevideov3.pth', false, false, 'free', 'pending_conversion'),
  ('realesrgan_general_x4_v3', 'Real-ESRGAN General x4 V3', 'upscaling',
   'realesr-general-x4v3.pth', 'pytorch', 'fp32', 4, '1', 'vanta-models',
   'source/upscaling/realesr-general-x4v3.pth', false, false, 'free', 'pending_conversion'),
  ('realesrgan_general_wdn_x4_v3', 'Real-ESRGAN General WDN x4 V3', 'upscaling',
   'realesr-general-wdn-x4v3.pth', 'pytorch', 'fp32', 4, '1', 'vanta-models',
   'source/upscaling/realesr-general-wdn-x4v3.pth', false, true, 'pro', 'pending_conversion'),
  ('rife_v426', 'RIFE v4.26', 'frame_interpolation',
   'rife_v4.26.safetensors', 'safetensors', 'fp32', 2, '1', 'vanta-models',
   'source/interpolation/rife_v4.26.safetensors', false, true, 'pro', 'pending_conversion'),
  ('isnet_anime_segmentation', 'ISNet Anime Segmentation', 'segmentation',
   'isnetis.onnx', 'onnx', 'fp32', null, '1', 'vanta-models',
   'models/segmentation/isnetis.onnx', false, false, 'special', 'pending_conversion'),
  ('lift_detect', 'Lift Detect', 'scene_detection',
   'lift-detect.v1.onnx', 'onnx', 'fp32', null, '1', 'vanta-models',
   'models/scene-detection/lift-detect.v1.onnx', false, false, 'free', 'pending_conversion')
on conflict (id) do update set
  display_name = excluded.display_name,
  feature = excluded.feature,
  file_name = excluded.file_name,
  format = excluded.format,
  precision = excluded.precision,
  scale_factor = excluded.scale_factor,
  access_tier = excluded.access_tier,
  runtime_engine = excluded.runtime_engine,
  updated_at = now();

update public.ai_models
set access_tier = 'free', requires_pro = false
where id in ('glide_x2_half', 'compact_general_x4');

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
  actor_role public.app_role;
  has_pro_access boolean := false;
  has_special_access boolean := false;
begin
  select p.role into actor_role
  from public.profiles p
  where p.id = actor_id;

  if actor_id is null or actor_role is null then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  select * into selected_model
  from public.ai_models
  where id = requested_model_id and is_available = true;

  if not found then
    raise exception 'Model unavailable' using errcode = 'P0002';
  end if;

  if actor_role <> 'admin'::public.app_role then
    select exists (
      select 1 from public.subscriptions s
      where s.user_id = actor_id
        and s.plan = 'pro'::public.subscription_plan
        and s.status in ('active'::public.subscription_status, 'trialing'::public.subscription_status)
        and s.current_period_end > now()
    ) into has_pro_access;

    select exists (
      select 1 from public.special_model_entitlements e
      where e.user_id = actor_id
        and e.model_id = selected_model.id
        and e.revoked_at is null
    ) into has_special_access;

    if selected_model.access_tier = 'pro' and not has_pro_access then
      raise exception 'Pro subscription required' using errcode = '42501';
    end if;
    if selected_model.access_tier = 'special' and not has_special_access then
      raise exception 'Special model entitlement required' using errcode = '42501';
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
    'precision', selected_model.precision,
    'runtime_engine', selected_model.runtime_engine,
    'access_tier', selected_model.access_tier
  );
end;
$$;

create or replace function public.get_model_license_claims(actor_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor_role public.app_role;
  pro_end timestamptz;
  pro_active boolean := false;
  free_ids jsonb;
  pro_ids jsonb;
  special_ids jsonb;
  admin_ids jsonb;
begin
  select p.role into actor_role
  from public.profiles p
  where p.id = actor_id;
  if actor_id is null or actor_role is null then
    raise exception 'Authenticated profile not found' using errcode = '42501';
  end if;

  select s.current_period_end into pro_end
  from public.subscriptions s
  where s.user_id = actor_id
    and s.plan = 'pro'::public.subscription_plan
    and s.status in ('active'::public.subscription_status, 'trialing'::public.subscription_status)
    and s.current_period_end > now()
  limit 1;
  pro_active := pro_end is not null;

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into free_ids
  from public.ai_models m where m.is_available and m.access_tier = 'free';

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into pro_ids
  from public.ai_models m where m.is_available and m.access_tier = 'pro';

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into special_ids
  from public.ai_models m
  join public.special_model_entitlements e on e.model_id = m.id
  where m.is_available and e.user_id = actor_id and e.revoked_at is null;

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into admin_ids
  from public.ai_models m where m.is_available;

  return jsonb_build_object(
    'role', actor_role,
    'pro_active', pro_active,
    'pro_expires_at', pro_end,
    'free_model_ids', free_ids,
    'pro_model_ids', case when pro_active then pro_ids else '[]'::jsonb end,
    'special_model_ids', special_ids,
    'admin_model_ids', case when actor_role = 'admin' then admin_ids else '[]'::jsonb end
  );
end;
$$;

revoke all on function public.authorize_model_download(uuid, text) from public, anon, authenticated;
grant execute on function public.authorize_model_download(uuid, text) to service_role;
revoke all on function public.get_model_license_claims(uuid) from public, anon, authenticated;
grant execute on function public.get_model_license_claims(uuid) to service_role;

commit;
