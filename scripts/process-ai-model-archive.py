#!/usr/bin/env python3
"""Validate and bundle original ONNX files without rewriting model graphs."""

from __future__ import annotations

import hashlib
import json
import pathlib
import re
import shutil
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


def tensor_metadata(value, model_id: str, input_count: int = 1) -> dict:
    tensor = value.type.tensor_type
    rank = len(tensor.shape.dim)
    dims = []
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
    import onnx
    import onnxruntime as ort
    from onnx import TensorProto

    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--archive", default="Archive.zip")
    parser.add_argument("--output", default="AIModels")
    parser.add_argument("--report", default="build/model-processing-report.json")
    args = parser.parse_args()

    archive = (ROOT / args.archive).resolve()
    if not archive.is_file() and (ROOT / "archive.zip").is_file():
        archive = ROOT / "archive.zip"
    if not archive.is_file():
        raise SystemExit(f"Model archive not found: {archive}")

    output = (ROOT / args.output).resolve()
    report_path = (ROOT / args.report).resolve()
    staging = ROOT / "build/model-archive-extracted"
    if staging.exists():
        shutil.rmtree(staging)
    safe_extract(archive, staging)

    runtime_dir = output / "Runtime"
    if runtime_dir.exists():
        shutil.rmtree(runtime_dir)
    runtime_dir.mkdir(parents=True, exist_ok=True)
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

        model = onnx.load(str(source), load_external_data=True)
        onnx.checker.check_model(model, full_check=True)
        if any(item.data_location == TensorProto.EXTERNAL for item in model.graph.initializer):
            raise RuntimeError(f"{source.name} uses external tensor data. Package external data before bundling.")

        runtime_target = runtime_dir / source.name
        shutil.copy2(source, runtime_target)

        session = ort.InferenceSession(str(runtime_target), providers=["CPUExecutionProvider"])
        initializer_names = {item.name for item in model.graph.initializer}
        inputs = [
            tensor_metadata(value, model_id, len(session.get_inputs()))
            for value in model.graph.input
            if value.name not in initializer_names
        ]
        outputs = [tensor_metadata(value, model_id) for value in model.graph.output]
        if not inputs or not outputs:
            raise RuntimeError(f"{source.name} does not expose model inputs and outputs.")

        source_size = source.stat().st_size
        checksum = sha256(source)
        if runtime_target.stat().st_size != source_size or sha256(runtime_target) != checksum:
            raise RuntimeError(f"Original model copy failed integrity verification: {source.name}")

        entries.append({
            "id": model_id,
            "display_name": display_name,
            "source_file_name": source.name,
            "source_format": "onnx",
            "source_size_bytes": source_size,
            "source_sha256": checksum,
            "runtime_file": f"Runtime/{source.name}",
            "runtime_format": "onnx",
            "runtime_size_bytes": source_size,
            "runtime_sha256": checksum,
            "runtime_engine": "onnxruntime",
            "input_metadata": inputs,
            "output_metadata": outputs,
            "smoke_test_status": "session_load_passed",
            "conversion_status": "original_onnx_validated",
        })
        print(f"{model_id}: original ONNX validated, {source_size} bytes, sha256={checksum}")

    manifest = {
        "schema_version": 4,
        "runtime": "onnxruntime",
        "runtime_version": ort.__version__,
        "models": entries,
    }
    output.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\\n", encoding="utf-8")
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps({
        "archive": archive.name,
        "archive_size_bytes": archive.stat().st_size,
        "runtime": "onnxruntime",
        "runtime_version": ort.__version__,
        "model_count": len(entries),
        "validated_count": len(entries),
        "models": entries,
    }, indent=2) + "\\n", encoding="utf-8")
    print(f"Validated and copied {len(entries)} original ONNX model(s) without graph modification.")


if __name__ == "__main__":
    main()
