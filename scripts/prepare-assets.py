#!/usr/bin/env python3
"""Generate and validate the VANTA Xcode asset catalog images."""

from __future__ import annotations

import argparse
import json
import struct
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scripts/generate-brand-assets.swift"
ASSETS = ROOT / "VANTAStudio/Resources/Assets.xcassets"
APP_ICON = ASSETS / "AppIcon.appiconset"
BRAND_MARK = ASSETS / "VANTABrandMark.imageset"
OUTPUTS = {
    APP_ICON / "AppIcon.png",
    BRAND_MARK / "VANTABrandMark.png",
}


def validate_manifests() -> None:
    expected = {
        APP_ICON / "Contents.json": ("AppIcon.png", "universal", "ios", "1024x1024", None),
        BRAND_MARK / "Contents.json": ("VANTABrandMark.png", "universal", None, None, "1x"),
    }
    for path, (filename, idiom, platform, size, scale) in expected.items():
        data = json.loads(path.read_text(encoding="utf-8"))
        images = data.get("images", [])
        if len(images) != 1:
            raise SystemExit(f"Expected one image entry in {path}")
        image = images[0]
        if image.get("filename") != filename or image.get("idiom") != idiom:
            raise SystemExit(f"Invalid image entry in {path}")
        if platform and image.get("platform") != platform:
            raise SystemExit(f"Invalid platform in {path}")
        if size and image.get("size") != size:
            raise SystemExit(f"Invalid app icon size in {path}")
        if scale and image.get("scale") != scale:
            raise SystemExit(f"Invalid image scale in {path}")
        if data.get("info", {}).get("version") != 1:
            raise SystemExit(f"Invalid asset catalog manifest version in {path}")


def validate_pngs() -> None:
    images = []
    for path in OUTPUTS:
        if not path.is_file():
            raise SystemExit(f"Generated asset is missing: {path}")
        data = path.read_bytes()
        if not data.startswith(b"\x89PNG\r\n\x1a\n") or len(data) < 24:
            raise SystemExit(f"Generated asset is not a valid PNG: {path}")
        if struct.unpack(">II", data[16:24]) != (1024, 1024):
            raise SystemExit(f"Generated asset must be 1024 x 1024: {path}")
        if data[25] != 2:
            raise SystemExit(f"Generated app icon must be RGB without an alpha channel: {path}")
        images.append(data)
    if images[0] != images[1]:
        raise SystemExit("App icon and in-app brand mark must use identical artwork.")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="Validate source and manifests without generating PNGs.")
    args = parser.parse_args()
    if not GENERATOR.is_file():
        raise SystemExit("Swift brand asset generator is missing.")
    validate_manifests()
    if args.check:
        print("VANTA asset generator and Xcode catalog manifests are valid.")
        return
    for output in OUTPUTS:
        output.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["swift", str(GENERATOR), str(APP_ICON / "AppIcon.png"), str(BRAND_MARK / "VANTABrandMark.png")],
        cwd=ROOT,
        check=True,
    )
    validate_pngs()
    print("Generated and verified the 1024 x 1024 VANTA app icon and in-app brand mark.")


if __name__ == "__main__":
    main()
