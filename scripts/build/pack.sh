#!/usr/bin/env bash
# Build the post-build single-executable packer into the SDK prefix.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
BASE_VERSION="$(cat "$ROOT/VERSION")"
VERSION="$BASE_VERSION"
if [[ -n "${AVELRA_BUILD_ID:-}" ]]; then
  VERSION="$(python3 "$ROOT/scripts/release/version.py" --base "$BASE_VERSION" --build-id "$AVELRA_BUILD_ID" --kind display)"
fi
export AVELRA_VERSION="$VERSION"

BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
LIBEXEC_DIR="${LIBEXEC_DIR:-$BUILD_DIR/libexec/avelra}"

mkdir -p "$LIBEXEC_DIR" "$BUILD_DIR/nimcache-pack"

nim c -d:release --opt:size --mm:orc -d:strip --hints:off \
  -d:avelraVersion="$VERSION" \
  --threads:on \
  --path:src \
  --nimcache:"$BUILD_DIR/nimcache-pack" \
  --out:"$LIBEXEC_DIR/avelra-pack" \
  src/bin/avelra_pack.nim
