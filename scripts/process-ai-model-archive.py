#!/usr/bin/env python3
"""Safely extract the PR model archive, validate ONNX graphs and convert them to Core ML."""

from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import shutil
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
MODEL_SUFFIXES = {".onnx", ".mlmodel", ".mlpackage"}
MAX_UNCOMPRESSED = 4 * 1024**3
MAX_FILES = 10000

KNOWN_MODELS = {
    "glide-x2-half.v1.onnx": ("glide_x2_half", "GLIDE x2"),
    "compact-general-x4.fp32.onnx": ("compact_general_x4", "Compact General x4"),
}


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while chunk := handle.read(1024 * 1024):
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


def model_identity(path: pathlib.Path) -> tuple[str, str]:
    key = path.name.lower()
    if key in KNOWN_MODELS:
        return KNOWN_MODELS[key]
    normalized = re.sub(r"[^a-z0-9]+", "_", path.stem.lower()).strip("_")
    return normalized[:64] or "unknown_model", path.stem.replace("_", " ").title()


def convert_onnx_to_coreml(source: pathlib.Path, destination: pathlib.Path) -> dict:
    import coremltools as ct
    import numpy as np
    import onnx
    import torch
    from onnx2torch import convert

    graph = onnx.load(str(source), load_external_data=True)
    onnx.checker.check_model(graph, full_check=True)
    initializer_names = {item.name for item in graph.graph.initializer}
    inputs = [item for item in graph.graph.input if item.name not in initializer_names]
    if not inputs:
        raise RuntimeError("ONNX graph has no runtime inputs.")

    dtype_map = {
        1: (torch.float32, np.float32),
        10: (torch.float16, np.float16),
        11: (torch.float64, np.float64),
        7: (torch.int64, np.int64),
        6: (torch.int32, np.int32),
        9: (torch.bool, np.bool_),
        2: (torch.uint8, np.uint8),
    }
    sample_tensors = []
    coreml_inputs = []
    sample_values = {}
    input_metadata = []

    for item in inputs:
        tensor_type = item.type.tensor_type
        if tensor_type.elem_type not in dtype_map:
            raise RuntimeError(f"Unsupported ONNX input element type {tensor_type.elem_type} for {item.name}.")
        torch_dtype, numpy_dtype = dtype_map[tensor_type.elem_type]
        shape = []
        for axis, dimension in enumerate(tensor_type.shape.dim):
            if dimension.dim_value > 0:
                value = dimension.dim_value
            elif axis == 0:
                value = 1
            elif axis in (2, 3) or axis >= len(tensor_type.shape.dim) - 2:
                value = 256
            elif axis == 1:
                value = 3
            else:
                value = 1
            if value > 2048:
                raise RuntimeError(f"Input dimension {value} is too large for {item.name}.")
            shape.append(value)
        if not shape:
            raise RuntimeError(f"Input {item.name} has no tensor shape.")
        tensor = torch.zeros(tuple(shape), dtype=torch_dtype)
        sample_tensors.append(tensor)
        sample_values[item.name] = np.zeros(tuple(shape), dtype=numpy_dtype)
        coreml_inputs.append(ct.TensorType(name=item.name, shape=tuple(shape), dtype=numpy_dtype))
        input_metadata.append({"name": item.name, "shape": shape, "onnx_element_type": tensor_type.elem_type})

    torch_model = convert(graph).eval()
    with torch.inference_mode():
        traced = torch.jit.trace(torch_model, tuple(sample_tensors), strict=False, check_trace=False)

    precision = ct.precision.FLOAT16 if any(token in source.name.lower() for token in ("half", "fp16")) else ct.precision.FLOAT32
    converted = ct.convert(
        traced,
        inputs=coreml_inputs,
        minimum_deployment_target=ct.target.iOS16,
        compute_precision=precision,
    )
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.exists():
        shutil.rmtree(destination)
    converted.save(str(destination))

    # Validate the generated package by loading it and running one prediction.
    runtime_model = ct.models.MLModel(str(destination))
    runtime_model.predict(sample_values)
    return {
        "runtime_package": str(destination.relative_to(destination.parents[1])),
        "input_metadata": input_metadata,
        "precision": "fp16" if precision == ct.precision.FLOAT16 else "fp32",
        "opset": [{"domain": op.domain, "version": op.version} for op in graph.opset_import],
        "node_count": len(graph.graph.node),
        "operators": sorted({node.op_type for node in graph.graph.node}),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--archive", default="Archive.zip")
    parser.add_argument("--output", default="VANTAStudio/Resources/AIModels")
    parser.add_argument("--report", default="build/model-processing-report.json")
    args = parser.parse_args()

    archive = (ROOT / args.archive).resolve()
    output = (ROOT / args.output).resolve()
    report_path = (ROOT / args.report).resolve()
    if not archive.is_file():
        alternate = ROOT / "archive.zip"
        if alternate.is_file():
            archive = alternate
        else:
            raise SystemExit(f"Model archive not found: {archive}")

    staging = ROOT / "build/model-archive-extracted"
    if staging.exists():
        shutil.rmtree(staging)
    if output.exists():
        shutil.rmtree(output)
    safe_extract(archive, staging)

    source_dir = output / "Original"
    converted_dir = output / "Converted"
    source_dir.mkdir(parents=True, exist_ok=True)
    converted_dir.mkdir(parents=True, exist_ok=True)

    candidates = sorted(
        path for path in staging.rglob("*")
        if path.is_file() and path.suffix.lower() in MODEL_SUFFIXES
    )
    if not candidates:
        raise SystemExit("No ONNX or Core ML models were found in the supplied archive.")

    entries = []
    converted_count = 0
    for source in candidates:
        model_id, display_name = model_identity(source)
        raw_target = source_dir / source.name
        if raw_target.exists():
            raw_target = source_dir / f"{model_id}-{source.name}"
        shutil.copy2(source, raw_target)

        entry = {
            "id": model_id,
            "display_name": display_name,
            "source_file_name": source.name,
            "source_relative_path": str(source.relative_to(staging)),
            "source_format": source.suffix.lower().lstrip("."),
            "source_size_bytes": source.stat().st_size,
            "source_sha256": sha256(source),
            "runtime_package": None,
            "conversion_status": "source_only",
            "input_metadata": [],
            "notes": [],
        }

        try:
            if source.suffix.lower() == ".onnx":
                package = converted_dir / f"{model_id}.mlpackage"
                metadata = convert_onnx_to_coreml(source, package)
                entry.update(metadata)
                entry["conversion_status"] = "converted_and_smoke_tested"
                entry["converted_size_bytes"] = sum(
                    file.stat().st_size for file in package.rglob("*") if file.is_file()
                )
                entry["converted_sha256_manifest"] = {
                    str(file.relative_to(package)): sha256(file)
                    for file in sorted(package.rglob("*")) if file.is_file()
                }
                converted_count += 1
            elif source.suffix.lower() in {".mlmodel", ".mlpackage"}:
                target = converted_dir / source.name
                if source.is_dir():
                    shutil.copytree(source, target)
                else:
                    shutil.copy2(source, target)
                entry["runtime_package"] = str(target.relative_to(output))
                entry["conversion_status"] = "preconverted_coreml"
                converted_count += 1
        except Exception as error:
            entry["conversion_status"] = "conversion_failed"
            entry["notes"].append(f"{type(error).__name__}: {error}")
            print(f"::warning::Could not convert {source.name}: {error}", file=sys.stderr)

        entries.append(entry)
        print(f"{source.name}: {entry['conversion_status']} ({entry['source_size_bytes']} bytes, sha256 {entry['source_sha256']})")

    manifest = {"schema_version": 1, "models": entries}
    output.mkdir(parents=True, exist_ok=True)
    (output / "AIModelManifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps({
        "archive": archive.name,
        "archive_size_bytes": archive.stat().st_size,
        "model_count": len(entries),
        "converted_count": converted_count,
        "models": entries,
    }, indent=2) + "\n", encoding="utf-8")

    if converted_count == 0:
        raise SystemExit("No model was converted to a usable Core ML package.")
    print(f"Converted {converted_count} of {len(entries)} model(s) to Core ML.")
    print(f"Bundle directory: {output}")


if __name__ == "__main__":
    main()
