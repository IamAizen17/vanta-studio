-- Allow optimized ONNX Runtime model files in the private model catalogue.
begin;

alter table public.ai_models
  drop constraint if exists ai_models_format,
  add constraint ai_models_format check (format in ('onnx', 'pytorch', 'safetensors', 'ort'));

commit;
