#!/usr/bin/env python3
"""Safely extract ONNX sources and prepare ONNX Runtime-compatible ONNX artifacts."""

from __future__ import annotations

import hashlib
import json
import pathlib
import re
import shutil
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
            if path.is_absolute() or ".." in path.parts or "\\" in info.filename or (path.parts and path.parts[0].endswith(":")):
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


def normalize_runtime_inputs(source: pathlib.Path, destination: pathlib.Path) -> list[str]:
    import onnx
    from onnx import TensorProto, helper

    model = onnx.load(str(source), load_external_data=True)
    onnx.checker.check_model(model, full_check=True)
    initializer_names = {item.name for item in model.graph.initializer}
    casts = []
    normalized_inputs = []
    for value in model.graph.input:
        if value.name in initializer_names or value.type.tensor_type.elem_type != TensorProto.FLOAT16:
            continue
        original_name = value.name
        cast_name = f"{original_name}__vanta_fp16"
        for node in model.graph.node:
            for index, input_name in enumerate(node.input):
                if input_name == original_name:
                    node.input[index] = cast_name
        casts.append(helper.make_node(
            "Cast",
            [original_name],
            [cast_name],
            to=TensorProto.FLOAT16,
            name=f"VANTA_InputCast_{len(casts)}",
        ))
        value.type.tensor_type.elem_type = TensorProto.FLOAT
        normalized_inputs.append(original_name)

    output_casts = []
    normalized_outputs = []
    for value in model.graph.output:
        if value.type.tensor_type.elem_type != TensorProto.FLOAT16:
            continue
        original_name = value.name
        cast_name = f"{original_name}__vanta_fp32"
        output_casts.append(helper.make_node(
            "Cast",
            [original_name],
            [cast_name],
            to=TensorProto.FLOAT,
            name=f"VANTA_OutputCast_{len(output_casts)}",
        ))
        value.name = cast_name
        value.type.tensor_type.elem_type = TensorProto.FLOAT
        normalized_outputs.append(original_name)

    for node in reversed(casts):
        model.graph.node.insert(0, node)
    model.graph.node.extend(output_casts)
    onnx.checker.check_model(model, full_check=True)
    destination.parent.mkdir(parents=True, exist_ok=True)
    onnx.save(model, str(destination))
    return {"inputs": normalized_inputs, "outputs": normalized_outputs}


def tensor_metadata(value, model_id: str, input_count: int = 1) -> dict:
    tensor = value.type.tensor_type
    dims = []
    rank = len(tensor.shape.dim)
    for axis, dimension in enumerate(tensor.shape.dim):
        if dimension.dim_value > 0:
            dims.append(int(dimension.dim_value))
        elif axis == 0:
            dims.append(1)
        elif rank == 4 and axis == 1:
            dims.append(6 if model_id == "glide_x2_half" and input_count == 1 else 3)
        elif axis >= rank - 2:
            dims.append(256)
        else:
            dims.append(0)
    types = {
        1: "tensor(float)", 2: "tensor(uint8)", 3: "tensor(int8)",
        6: "tensor(int32)", 7: "tensor(int64)", 9: "tensor(bool)",
        10: "tensor(float16)", 11: "tensor(double)",
    }
    return {
        "name": value.name,
        "shape": dims,
        "element_type": types.get(tensor.elem_type, f"tensor(onnx_type_{tensor.elem_type})"),
    }


def main() -> None:
    import numpy as np
    import onnx
    import onnxruntime as ort
    from onnx import TensorProto

    args = sys.argv[1:]
    archive_arg = pathlib.Path(args[args.index("--archive") + 1]) if "--archive" in args else pathlib.Path("Archive.zip")
    output_arg = pathlib.Path(args[args.index("--output") + 1]) if "--output" in args else pathlib.Path("AIModels")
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
    safe_extract(archive, staging)

    original_dir = output / "Original"
    runtime_dir = output / "Runtime"
    for directory in (original_dir, runtime_dir):
        if directory.exists():
            shutil.rmtree(directory)
        directory.mkdir(parents=True, exist_ok=True)
    manifest_path = output / "AIModelManifest.json"
    if manifest_path.exists():
        manifest_path.unlink()

    candidates = sorted(
        path for path in staging.rglob("*.onnx")
        if path.is_file() and not path.name.startswith("._")
    )
    if not candidates:
        raise SystemExit("No ONNX models were found in the supplied archive.")

    entries = []
    seen_ids = set()
    for source in candidates:
        model_id, display_name = identity(source)
        if model_id in seen_ids:
            raise RuntimeError(f"Duplicate model identity discovered: {model_id}")
        seen_ids.add(model_id)

        source_model = onnx.load(str(source), load_external_data=True)
        onnx.checker.check_model(source_model, full_check=True)
        if any(item.data_location == TensorProto.EXTERNAL for item in source_model.graph.initializer):
            raise RuntimeError(f"{source.name} uses external tensor data. Package external data before bundling.")

        original_target = original_dir / source.name
        runtime_target = runtime_dir / source.name
        shutil.copy2(source, original_target)
        normalization = normalize_runtime_inputs(source, runtime_target)

        session = ort.InferenceSession(str(runtime_target), providers=["CPUExecutionProvider"])
        initializer_names = {item.name for item in source_model.graph.initializer}
        runtime_model = onnx.load(str(runtime_target))
        inputs = [tensor_metadata(value, model_id, len(session.get_inputs())) for value in runtime_model.graph.input if value.name not in initializer_names]
        outputs = [tensor_metadata(value, model_id) for value in runtime_model.graph.output]
        if not inputs or not outputs:
            raise RuntimeError(f"{source.name} does not expose model inputs and outputs.")

        dtype_map = {
            "tensor(float)": np.float32, "tensor(float16)": np.float16,
            "tensor(uint8)": np.uint8, "tensor(int8)": np.int8,
            "tensor(int32)": np.int32, "tensor(int64)": np.int64,
            "tensor(bool)": np.bool_, "tensor(double)": np.float64,
        }
        feed = {}
        for item in session.get_inputs():
            shape = [int(value) if isinstance(value, int) and value > 0 else 0 for value in item.shape]
            if len(shape) == 4:
                shape[0] = shape[0] or 1
                shape[1] = shape[1] or (6 if model_id == "glide_x2_half" and len(session.get_inputs()) == 1 else 3)
                shape[2] = shape[2] or 256
                shape[3] = shape[3] or 256
            shape = [value or 1 for value in shape]
            dtype = dtype_map.get(item.type)
            if dtype is None:
                raise RuntimeError(f"Unsupported input type {item.type} in {source.name}.")
            feed[item.name] = np.zeros(shape, dtype=dtype)

        result = session.run(None, feed)
        if not result or any(
            not np.isfinite(value).all()
            for value in result
            if hasattr(value, "dtype") and value.dtype.kind == "f"
        ):
            raise RuntimeError(f"{source.name} failed its CPU inference smoke test.")

        source_size = original_target.stat().st_size
        runtime_size = runtime_target.stat().st_size
        entries.append({
            "id": model_id,
            "display_name": display_name,
            "source_file_name": source.name,
            "source_format": "onnx",
            "source_size_bytes": source_size,
            "source_sha256": sha256(original_target),
            "runtime_file": f"Runtime/{source.name}",
            "runtime_format": "onnx",
            "runtime_size_bytes": runtime_size,
            "runtime_sha256": sha256(runtime_target),
            "runtime_engine": "onnxruntime",
            "fp16_inputs_normalized_to_fp32": normalized_inputs["inputs"],
            "fp16_outputs_normalized_to_fp32": normalized_inputs["outputs"],
            "input_metadata": inputs,
            "output_metadata": outputs,
            "smoke_test_status": "cpu_inference_passed",
            "conversion_status": "onnx_runtime_compatible",
        })
        print(f"{model_id}: validated ONNX runtime artifact, {runtime_size} bytes, sha256={sha256(runtime_target)}")

    manifest = {
        "schema_version": 3,
        "runtime": "onnxruntime",
        "runtime_version": ort.__version__,
        "models": entries,
    }
    output.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps({
        "archive": archive.name,
        "archive_size_bytes": archive.stat().st_size,
        "runtime": "onnxruntime",
        "runtime_version": ort.__version__,
        "model_count": len(entries),
        "validated_count": len(entries),
        "models": entries,
    }, indent=2) + "\n", encoding="utf-8")
    print(f"Validated {len(entries)} ONNX model(s); preserved source files and produced ONNX runtime-compatible files.")


if __name__ == "__main__":
    main()
