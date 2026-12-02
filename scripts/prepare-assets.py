#!/usr/bin/env python3
"""Materialize the checked-in VANTA brand PNG into Xcode asset catalogs."""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "VANTAStudio/Resources/Brand/VANTABrandMark.png.b64"
EXPECTED_SHA256 = "84e3a203bb70a68798f46500f0739d51eca2322f87685d5ea9f0c6377dd9f7b3"
ASSETS = ROOT / "VANTAStudio/Resources/Assets.xcassets"
OUTPUTS = {
    ASSETS / "AppIcon.appiconset/AppIcon.png",
    ASSETS / "VANTABrandMark.imageset/VANTABrandMark.png",
}


def load_source() -> bytes:
    encoded = SOURCE.read_text(encoding="ascii").strip()
    data = base64.b64decode(encoded, validate=True)
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise SystemExit("Brand asset is not a PNG file.")
    if len(data) < 24 or struct.unpack(">II", data[16:24]) != (1024, 1024):
        raise SystemExit("Brand asset must be exactly 1024 x 1024 pixels.")
    digest = hashlib.sha256(data).hexdigest()
    if digest != EXPECTED_SHA256:
        raise SystemExit(f"Brand asset checksum mismatch: {digest}")
    return data


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="Validate source without writing build assets.")
    args = parser.parse_args()
    data = load_source()
    if args.check:
        print("VANTA brand asset source is valid (1024x1024 PNG, SHA-256 verified).")
        return
    for destination in OUTPUTS:
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
        if destination.stat().st_size != len(data):
            raise SystemExit(f"Failed to write complete asset: {destination}")
    print("Generated AppIcon and VANTABrandMark asset catalog images.")


if __name__ == "__main__":
    main()
