# VANTA AI Runtime (Deferred)

> Deferred from the active iOS app target while VANTA prioritizes authentication, account data and core compression stability. The runtime source, model archive and backend catalogue are retained for a later implementation milestone. No AI inference or model-download UI is included in the current app build.

## Architecture

VANTA separates model storage, runtime selection, inference and media transport.

- Model Library verifies downloaded model identity, size and SHA-256 before installation.
- AIModelProcessingService retains ONNX Runtime sessions; AIModelRuntimeRegistry resolves and caches Core ML sessions from explicit catalogue metadata. Runtime selection never relies on a filename extension alone.
- AIModelInferenceSession represents a loaded model session.
- AIModelMemoryManager provides a bounded output cache keyed by model identity, model version and source-frame content hash.
- AIFramePipeline serializes inference by default to prevent multiple large image tensors from exhausting device memory.
- FFmpeg or AVFoundation owns media demuxing, decoding, timestamps, audio handling and encoding. The frame pipeline receives decoded image buffers and returns processed frames.

## Runtime and format policy

| Source format | Runtime engine | Status |
| --- | --- | --- |
| ONNX | ONNX Runtime with Core ML Execution Provider | Deferred; not linked in the current iOS app target |
| Core ML .mlmodel / .mlpackage | Core ML | Prototype retained; not linked in the current iOS app target |
| ExecuTorch .pte | ExecuTorch | Registry extension point; framework not linked yet |
| PyTorch .pth | Convert offline to Core ML or ExecuTorch | Never load a checkpoint directly in the iOS app |
| SafeTensors | Convert offline to a supported runtime artifact | Never treat the container format as an executable graph |
| TFLite | TensorFlow Lite | Future backend |
| GGUF | llama.cpp | Separate text/multimodal runtime, not a video frame backend |

A source format and runtime format are separate catalogue properties. For example, a PyTorch checkpoint can be the source artifact while a generated .pte or compiled Core ML model is the installed runtime artifact. Conversion must preserve provenance and record the source and runtime checksums independently. The app bundle contains only the verified runtime artifact; the original model archive and source checksums remain outside the app resources to avoid doubling IPA size.

## Memory and concurrency

The frame cache is cost-limited to 64 MiB by default and holds at most eight frames. iOS memory-warning notifications clear it and lower the limit to 16 MiB until reset. Cache limits can be reduced under memory pressure. Model sessions are released when iOS reports memory pressure and reloaded on demand. Inference is serialized by default. This is intentionally conservative for older devices; parallel inference should only be enabled after device benchmarks demonstrate that it improves throughput without increasing memory pressure.

Do not preload an entire video. Keep a small bounded decode queue, feed frames to inference, then hand processed frames to the encoder. Frame timestamps and audio packets remain owned by the media pipeline.

## Model contract

Each published model must declare:
- Stable model ID and version.
- Source format and runtime engine.
- Runtime artifact filename and format.
- Input/output tensor or image feature metadata.
- Task contract, including frame count and temporal ordering.
- Required preprocessing, normalization, color space and output interpretation.
- SHA-256 and byte size for both source and runtime artifacts.

The Core ML backend currently accepts models with one or more image inputs and at least one image output. Downloaded Core ML artifacts are currently limited to single-file .mlmodel files; bundled .mlpackage and .mlmodelc resources can also be loaded. Tensor-only Core ML graphs and custom model-specific preprocessing require a dedicated adapter. ExecuTorch, TFLite and llama.cpp must be registered as separate backends before their formats are advertised as runnable.

## Security

Only load model artifacts from the app bundle or VANTA's verified Application Support model directory. Never load a model from an arbitrary URL or unverified temporary download. Keep licence checks in front of session creation and inference.
## Runtime packaging (archived)

The former ONNX Runtime packaging workflow is intentionally disabled. The current app target excludes AI inference sources and does not resolve ONNX Runtime or CocoaPods. The old build script and model validation tooling are retained as research assets; they are not part of normal app builds. Reintroducing inference requires an isolated runtime proof-of-concept, verified binary provenance, model compatibility tests and a separate approved CI workflow.
