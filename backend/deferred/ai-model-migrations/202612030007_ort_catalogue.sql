-- Expand the private catalogue to describe source and installed runtime artifacts separately.
begin;

alter table public.ai_models
  add column if not exists source_format text not null default 'onnx',
  drop constraint if exists ai_models_format,
  add constraint ai_models_format check (
    format in ('onnx', 'ort', 'mlmodel', 'mlpackage', 'mlmodelc', 'pte', 'tflite', 'gguf')
  ),
  add constraint ai_models_source_format check (
    source_format in ('onnx', 'ort', 'mlmodel', 'mlpackage', 'mlmodelc', 'pte', 'pt', 'pth', 'pytorch', 'safetensors', 'tflite', 'gguf')
  );

create or replace function public.authorize_model_download(
  actor_id uuid,
  requested_model_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $vanta$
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
    'source_format', selected_model.source_format,
    'precision', selected_model.precision,
    'runtime_engine', selected_model.runtime_engine,
    'access_tier', selected_model.access_tier
  );
end;
$vanta$;

revoke all on function public.authorize_model_download(uuid, text) from public, anon, authenticated;
grant execute on function public.authorize_model_download(uuid, text) to service_role;

commit;
