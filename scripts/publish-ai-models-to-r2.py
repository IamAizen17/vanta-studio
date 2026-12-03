#!/usr/bin/env python3
"""Publish validated ONNX runtime artifacts to private R2 and update Supabase."""

from __future__ import annotations

import hashlib
import json
import os
import pathlib
import urllib.error
import urllib.parse
import urllib.request

import boto3

ROOT = pathlib.Path(__file__).resolve().parents[1]


def digest(path: pathlib.Path) -> str:
    hasher = hashlib.sha256()
    with path.open("rb") as stream:
        while chunk := stream.read(1024 * 1024):
            hasher.update(chunk)
    return hasher.hexdigest()


def update_catalogue(base_url: str, service_key: str, model_id: str, payload: dict) -> None:
    query = urllib.parse.urlencode({"id": f"eq.{model_id}"})
    request = urllib.request.Request(
        f"{base_url.rstrip('/')}/rest/v1/ai_models?{query}",
        data=json.dumps(payload).encode("utf-8"),
        method="PATCH",
        headers={
            "apikey": service_key,
            "Authorization": f"Bearer {service_key}",
            "Content-Type": "application/json",
            "Prefer": "return=representation",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            body = response.read()
            if response.status not in (200, 204):
                raise RuntimeError(f"Supabase catalogue update failed with HTTP {response.status}.")
            if response.status == 200 and not json.loads(body or b"[]"):
                raise RuntimeError(f"No ai_models row matched model ID {model_id}.")
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")[:1000]
        raise RuntimeError(f"Supabase catalogue update failed ({error.code}): {detail}") from error


def main() -> None:
    manifest_path = ROOT / "AIModels/AIModelManifest.json"
    if not manifest_path.is_file():
        raise SystemExit("AIModelManifest.json is missing. Run model validation first.")
    required = [
        "R2_ACCOUNT_ID",
        "R2_PUBLISH_ACCESS_KEY_ID",
        "R2_PUBLISH_SECRET_ACCESS_KEY",
        "SUPABASE_URL",
        "SUPABASE_SERVICE_ROLE_KEY",
    ]
    missing = [name for name in required if not os.environ.get(name)]
    if missing:
        raise SystemExit("Missing secure publishing environment: " + ", ".join(missing))

    bucket = os.environ.get("R2_BUCKET", "vanta-models")
    client = boto3.client(
        "s3",
        endpoint_url=f"https://{os.environ['R2_ACCOUNT_ID']}.r2.cloudflarestorage.com",
        aws_access_key_id=os.environ["R2_PUBLISH_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["R2_PUBLISH_SECRET_ACCESS_KEY"],
        region_name="auto",
    )
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    published = 0
    for model in manifest["models"]:
        runtime_file = model.get("runtime_file")
        if not runtime_file or model.get("runtime_format") != "onnx":
            print(f"Skipping {model['id']}: no supported ONNX runtime artifact.")
            continue
        path = (manifest_path.parent / runtime_file).resolve()
        if manifest_path.parent.resolve() not in path.parents or not path.is_file() or path.suffix != ".onnx":
            raise RuntimeError(f"Invalid ONNX model path for {model['id']}.")
        file_name = model["source_file_name"]
        key = f"models/onnx/{model['id']}/v1/{file_name}"
        size = path.stat().st_size
        checksum = digest(path)
        if size != model["runtime_size_bytes"] or checksum != model["runtime_sha256"]:
            raise RuntimeError(f"Model integrity changed after validation: {model['id']}.")
        client.upload_file(
            str(path),
            bucket,
            key,
            ExtraArgs={
                "ContentType": "application/onnx",
                "Metadata": {
                    "model-id": model["id"],
                    "model-version": "1",
                    "sha256": checksum,
                },
            },
        )
        update_catalogue(
            os.environ["SUPABASE_URL"],
            os.environ["SUPABASE_SERVICE_ROLE_KEY"],
            model["id"],
            {
                "file_name": file_name,
                "format": "onnx",
                "source_format": "onnx",
                "version": "1",
                "storage_bucket": bucket,
                "storage_key": key,
                "size_bytes": size,
                "sha256": checksum,
                "runtime_engine": "onnxruntime",
                "is_available": True,
                "is_bundled": True,
            },
        )
        published += 1
        print(f"Published {model['id']}: {size} bytes, sha256={checksum}, key={key}")
    print(f"Published and enabled {published} ONNX runtime artifact(s) in the private R2 catalogue.")


if __name__ == "__main__":
    main()
