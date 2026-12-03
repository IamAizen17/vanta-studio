#!/usr/bin/env bash
set -euo pipefail

ORT_VERSION="${ORT_VERSION:-1.24.2}"
ORT_TAG="v${ORT_VERSION}"
ORT_SOURCE="${ORT_SOURCE:-${RUNNER_TEMP:-/tmp}/onnxruntime-${ORT_VERSION}}"
ORT_PODS="${RUNNER_TEMP:-/tmp}/onnxruntime-pods-${ORT_VERSION}"

if ! command -v cmake >/dev/null 2>&1; then brew install cmake; fi
if ! command -v ninja >/dev/null 2>&1; then brew install ninja; fi
if ! command -v pod >/dev/null 2>&1; then brew install cocoapods; fi

if [[ -n "${ONNXRUNTIME_SOURCE_TOKEN:-}" ]]; then
  export GIT_CONFIG_COUNT=1
  export GIT_CONFIG_KEY_0="http.extraheader"
  export GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$ONNXRUNTIME_SOURCE_TOKEN" | base64)"
fi

if ! git -C "$ORT_SOURCE" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if ! git clone --depth 1 --branch "$ORT_TAG" \
    https://github.com/microsoft/onnxruntime.git "$ORT_SOURCE"; then
    unset GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 2>/dev/null || true
    echo "::error::Could not retrieve the official ONNX Runtime source. Configure the ONNXRUNTIME_SOURCE_TOKEN Actions secret with read-only access to the public repository, or provide ORT_SOURCE."
    exit 1
  fi
fi

if ! git -C "$ORT_SOURCE" submodule update --init --depth 1 cmake/external/onnx; then
  unset GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 2>/dev/null || true
  echo "::error::Could not retrieve the pinned ONNX dependency submodule."
  exit 1
fi
unset GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 2>/dev/null || true

BUILD_SCRIPT="$ORT_SOURCE/tools/ci_build/github/apple/build_and_assemble_apple_pods.py"
SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_SETTINGS="$SCRIPT_ROOT/scripts/onnxruntime-ios-build-settings.json"
[[ -s "$BUILD_SCRIPT" ]] || { echo "::error::Official ONNX Runtime Apple pod builder is missing."; exit 1; }
[[ -s "$BUILD_SETTINGS" ]] || { echo "::error::Official ONNX Runtime Apple build settings are missing."; exit 1; }

python3 "$BUILD_SCRIPT" \
  --staging-dir "$ORT_PODS" \
  --build-settings-file "$BUILD_SETTINGS"

[[ -s "$ORT_PODS/onnxruntime-objc/onnxruntime-objc.podspec" ]] || {
  echo "::error::Official ONNX Runtime Objective-C pod was not produced."
  exit 1
}
[[ -s "$ORT_PODS/onnxruntime-c/onnxruntime-c.podspec" ]] || {
  echo "::error::Official ONNX Runtime C pod was not produced."
  exit 1
}

export ONNXRUNTIME_PODS_DIR="$ORT_PODS"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "ONNXRUNTIME_PODS_DIR=$ORT_PODS" >> "$GITHUB_ENV"
fi
echo "Built ONNX Runtime ${ORT_VERSION} iOS pods from the official Microsoft release source."
