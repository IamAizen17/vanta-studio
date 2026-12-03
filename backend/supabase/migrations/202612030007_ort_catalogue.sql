-- Expand the private catalogue to describe source and installed runtime artifacts separately.
begin;

alter table public.ai_models
  drop constraint if exists ai_models_format,
  add constraint ai_models_format check (
    format in ('onnx', 'ort', 'mlmodel', 'mlpackage', 'mlmodelc', 'pte', 'pt', 'pytorch', 'pth', 'safetensors', 'tflite', 'gguf')
  );

commit;
