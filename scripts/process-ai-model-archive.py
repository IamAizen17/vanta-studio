#!/usr/bin/env python3
"""Safely extract ONNX sources, normalize FP16 I/O, and export optimized ORT models."""

from __future__ import annotations

import hashlib
import json
import pathlib
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
MAX_UNCOMPRESSED = 4 * 1024**3
MAX_FILES = 10000
KNOWN_MODELS = {
    "glide-x2-half.v1.onnx": ("glide_x2_half", "GLIDE x2"),
    "compact-general-x4.fp32.onnx": ("compact_general_x4", "Compact General x4"),
}


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while chunk := stream.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def safe_extract(archive: pathlib.Path, destination: pathlib.Path) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    total = 0
    with zipfile.ZipFile(archive) as source:
        infos = source.infolist()
        if len(infos) > MAX_FILES:
            raise SystemExit(f"Archive contains too many entries: {len(infos)}")
        for info in infos:
            path = pathlib.PurePosixPath(info.filename)
            if path.is_absolute() or ".." in path.parts or "\\" in info.filename:
                raise SystemExit(f"Unsafe archive path: {info.filename}")
            if info.is_dir() or info.filename.startswith("__MACOSX/"):
                continue
            mode = info.external_attr >> 16
            if mode & 0o170000 == 0o120000:
                raise SystemExit(f"Archive symlinks are not allowed: {info.filename}")
            total += info.file_size
            if total > MAX_UNCOMPRESSED:
                raise SystemExit("Archive uncompressed size exceeds the 4 GiB safety limit.")
            target = destination.joinpath(*path.parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            with source.open(info) as reader, target.open("wb") as writer:
                shutil.copyfileobj(reader, writer, length=1024 * 1024)


def identity(path: pathlib.Path) -> tuple[str, str]:
    known = KNOWN_MODELS.get(path.name.lower())
    if known:
        return known
    normalized = re.sub(r"[^a-z0-9]+", "_", path.stem.lower()).strip("_")
    return normalized[:64] or "unknown_model", path.stem.replace("_", " ").title()


def normalize_fp16_io(source: pathlib.Path, destination: pathlib.Path) -> dict:
    import onnx
    from onnx import TensorProto, helper

    model = onnx.load(str(source), load_external_data=True)
    onnx.checker.check_model(model, full_check=True)
    initializer_names = {item.name for item in model.graph.initializer}
    input_casts = []
    normalized_inputs = []

    for value in model.graph.input:
        if value.name in initializer_names:
            continue
        tensor = value.type.tensor_type
        if tensor.elem_type != TensorProto.FLOAT16:
            continue
        original_name = value.name
        cast_name = f"{original_name}__vanta_fp16"
        for node in model.graph.node:
            for index, node_input in enumerate(node.input):
                if node_input == original_name:
                    node.input[index] = cast_name
        input_casts.append(helper.make_node(
            "Cast", [original_name], [cast_name],
            to=TensorProto.FLOAT16,
            name=f"VANTA_InputCast_{len(input_casts)}",
        ))
        tensor.elem_type = TensorProto.FLOAT
        normalized_inputs.append(original_name)

    output_casts = []
    normalized_outputs = []
    for value in model.graph.output:
        tensor = value.type.tensor_type
        if tensor.elem_type != TensorProto.FLOAT16:
            continue
        original_name = value.name
        cast_name = f"{original_name}__vanta_fp32"
        output_casts.append(helper.make_node(
            "Cast", [original_name], [cast_name],
            to=TensorProto.FLOAT,
            name=f"VANTA_OutputCast_{len(output_casts)}",
        ))
        value.name = cast_name
        tensor.elem_type = TensorProto.FLOAT
        normalized_outputs.append(original_name)

    for node in reversed(input_casts):
        model.graph.node.insert(0, node)
    model.graph.node.extend(output_casts)
    onnx.checker.check_model(model, full_check=True)
    destination.parent.mkdir(parents=True, exist_ok=True)
    onnx.save(model, str(destination))
    return {"inputs": normalized_inputs, "outputs": normalized_outputs}


def shape_for_runtime(shape: list, model_id: str, input_count: int = 1) -> list[int]:
    result = []
    for axis, dimension in enumerate(shape):
        if isinstance(dimension, int) and dimension > 0:
            value = dimension
        elif axis == 0:
            value = 1
        elif axis == 1:
            value = 6 if model_id == "glide_x2_half" and input_count == 1 else 3
        elif axis >= len(shape) - 2:
            value = 256
        else:
            value = 1
        if value > 4096:
            raise RuntimeError(f"Input dimension {value} exceeds the mobile processing limit.")
        result.append(value)
    return result


def main() -> None:
    import numpy as np
    import onnxruntime as ort

    args = sys.argv[1:]
    archive_arg = pathlib.Path(args[args.index("--archive") + 1]) if "--archive" in args else pathlib.Path("Archive.zip")
    output_arg = pathlib.Path(args[args.index("--output") + 1]) if "--output" in args else pathlib.Path("VANTAStudio/Resources/AIModels")
    report_arg = pathlib.Path(args[args.index("--report") + 1]) if "--report" in args else pathlib.Path("build/model-processing-report.json")
    archive = (ROOT / archive_arg).resolve()
    if not archive.is_file() and (ROOT / "archive.zip").is_file():
        archive = ROOT / "archive.zip"
    if not archive.is_file():
        raise SystemExit(f"Model archive not found: {archive}")

    output = (ROOT / output_arg).resolve()
    report_path = (ROOT / report_arg).resolve()
    staging = ROOT / "build/model-archive-extracted"
    if staging.exists():
        shutil.rmtree(staging)
    if output.exists():
        shutil.rmtree(output)
    safe_extract(archive, staging)

    original_dir = output / "Original"
    converted_dir = output / "Converted"
    original_dir.mkdir(parents=True, exist_ok=True)
    converted_dir.mkdir(parents=True, exist_ok=True)

    candidates = sorted(
        path for path in staging.rglob("*.onnx")
        if path.is_file() and not path.name.startswith("._")
    )
    if not candidates:
        raise SystemExit("No ONNX models were found in the supplied archive.")

    entries = []
    for source in candidates:
        model_id, display_name = identity(source)
        original_target = original_dir / source.name
        if original_target.exists():
            original_target = original_dir / f"{model_id}-{source.name}"
        shutil.copy2(source, original_target)

        normalized_onnx = converted_dir / f"{model_id}.onnx"
        casted = normalize_fp16_io(source, normalized_onnx)
        subprocess.run([
            sys.executable,
            "-m",
            "onnxruntime.tools.convert_onnx_models_to_ort",
            "--optimization_style",
            "Runtime",
            str(normalized_onnx),
        ], check=True, cwd=ROOT)
        runtime_file = normalized_onnx.with_suffix(".ort")
        if not runtime_file.is_file() or runtime_file.stat().st_size == 0:
            raise RuntimeError(f"ORT conversion did not produce a runtime file for {source.name}.")

        session = ort.InferenceSession(str(runtime_file), providers=["CPUExecutionProvider"])
        inputs = [{
            "name": item.name,
            "shape": shape_for_runtime(item.shape, model_id, len(session.get_inputs())),
            "element_type": item.type,
        } for item in session.get_inputs()]
        outputs = [{
            "name": item.name,
            "shape": shape_for_runtime(item.shape, model_id),
            "element_type": item.type,
        } for item in session.get_outputs()]

        smoke_status = "session_loaded"
        smoke_error = None
        try:
            feed = {}
            for item in inputs:
                dtype = {
                    "tensor(float)": np.float32,
                    "tensor(float16)": np.float16,
                    "tensor(uint8)": np.uint8,
                    "tensor(int8)": np.int8,
                    "tensor(int32)": np.int32,
                    "tensor(int64)": np.int64,
                    "tensor(bool)": np.bool_,
                }.get(item["element_type"])
                if dtype is None:
                    raise RuntimeError(f"Unsupported smoke-test input type: {item['element_type']}")
                feed[item["name"]] = np.zeros(item["shape"], dtype=dtype)
            result = session.run(None, feed)
            if not result or any(
                not np.isfinite(value).all()
                for value in result
                if value.dtype.kind == "f"
            ):
                raise RuntimeError("Model returned an empty or non-finite smoke-test output.")
            smoke_status = "cpu_inference_passed"
        except Exception as error:
            smoke_status = "session_loaded_smoke_test_failed"
            smoke_error = f"{type(error).__name__}: {error}"
            print(f"::warning::{model_id} loaded as ORT but smoke inference failed: {smoke_error}", file=sys.stderr)

        entry = {
            "id": model_id,
            "display_name": display_name,
            "source_file_name": source.name,
            "source_format": "onnx",
            "source_size_bytes": source.stat().st_size,
            "source_sha256": sha256(source),
            "runtime_file": f"Converted/{runtime_file.name}",
            "runtime_format": "ort",
            "runtime_size_bytes": runtime_file.stat().st_size,
            "runtime_sha256": sha256(runtime_file),
            "runtime_engine": "onnxruntime",
            "optimization_style": "Runtime",
            "fp16_inputs_normalized_to_fp32": casted["inputs"],
            "fp16_outputs_normalized_to_fp32": casted["outputs"],
            "input_metadata": inputs,
            "output_metadata": outputs,
            "smoke_test_status": smoke_status,
            "conversion_status": "ort_converted_and_session_loaded",
        }
        if smoke_error:
            entry["notes"] = [smoke_error]
        entries.append(entry)
        print(
            f"{model_id}: {runtime_file.stat().st_size} bytes, "
            f"sha256={entry['runtime_sha256']}, smoke={smoke_status}"
        )

    manifest = {
        "schema_version": 2,
        "runtime": "onnxruntime",
        "runtime_version": ort.__version__,
        "models": entries,
    }
    output.mkdir(parents=True, exist_ok=True)
    (output / "AIModelManifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps({
        "archive": archive.name,
        "archive_size_bytes": archive.stat().st_size,
        "runtime": "onnxruntime",
        "runtime_version": ort.__version__,
        "model_count": len(entries),
        "converted_count": len(entries),
        "models": entries,
    }, indent=2) + "\n", encoding="utf-8")
    print(f"Converted {len(entries)} ONNX model(s) to ORT format and loaded each model.")


if __name__ == "__main__":
    main()
