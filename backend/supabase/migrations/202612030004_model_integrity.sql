-- Require immutable integrity metadata before a model can be offered for download.
begin;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'ai_models_available_metadata'
      and conrelid = 'public.ai_models'::regclass
  ) then
    alter table public.ai_models
      add constraint ai_models_available_metadata
      check (
        not is_available
        or (size_bytes is not null and sha256 is not null)
      );
  end if;
end;
$$;

commit;
