-- Include model binaries packaged in the current IPA in signed access licences
-- without exposing them through the remote R2 download route.
begin;

alter table public.ai_models
  add column if not exists is_bundled boolean not null default false;

update public.ai_models
set file_name = 'glide-x2-half.v1.onnx',
    size_bytes = 10587472,
    sha256 = '0988ca37b5e83f3a27a955c5982abb9fee0bc7d9c2630863c7fc5bb555ca586e',
    is_bundled = true,
    is_available = false,
    requires_pro = false,
    access_tier = 'free',
    runtime_engine = 'onnxruntime',
    updated_at = now()
where id = 'glide_x2_half';

update public.ai_models
set file_name = 'compact-general-x4.fp32.onnx',
    size_bytes = 4868770,
    sha256 = '22f185cc5fbb73d6dcd57c9727024d5b361883b07517e85334f8452d9455cadf',
    is_bundled = true,
    is_available = false,
    requires_pro = false,
    access_tier = 'free',
    runtime_engine = 'onnxruntime',
    updated_at = now()
where id = 'compact_general_x4';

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
  from public.ai_models m
  where (m.is_available or m.is_bundled) and m.access_tier = 'free';

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into pro_ids
  from public.ai_models m
  where (m.is_available or m.is_bundled) and m.access_tier = 'pro';

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into special_ids
  from public.ai_models m
  join public.special_model_entitlements e on e.model_id = m.id
  where (m.is_available or m.is_bundled)
    and e.user_id = actor_id
    and e.revoked_at is null;

  select coalesce(jsonb_agg(m.id order by m.id), '[]'::jsonb) into admin_ids
  from public.ai_models m
  where m.is_available or m.is_bundled;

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

revoke all on function public.get_model_license_claims(uuid) from public, anon, authenticated;
grant execute on function public.get_model_license_claims(uuid) to service_role;

commit;
