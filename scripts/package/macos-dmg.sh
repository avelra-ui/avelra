#!/usr/bin/env bash
# Package a staged macOS SDK release as an unsigned DMG.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RELEASE_DIR="${1:-}"
if [[ -z "$RELEASE_DIR" ]]; then
  echo "usage: $0 <release-dir>" >&2
  exit 2
fi
VERSION="$(cat "$ROOT/VERSION")"
BUILD_VERSION="$VERSION"
if [[ -n "${AVELRA_BUILD_ID:-}" ]]; then
  BUILD_VERSION="$(python3 "$ROOT/scripts/release/version.py" --base "$VERSION" --build-id "$AVELRA_BUILD_ID" --kind display)"
fi
ARTIFACT_LABEL="${AVELRA_ARTIFACT_LABEL:-$VERSION}"
TARGET="${AVELRA_TARGET:-macos-x64}"
TREE="$RELEASE_DIR/tree"
ARTIFACTS="$RELEASE_DIR/artifacts"
OUT="$ARTIFACTS/avelra-$ARTIFACT_LABEL-$TARGET.dmg"

[[ -f "$TREE/bin/avelra" ]] || { echo "release tree is missing bin/avelra" >&2; exit 1; }
mkdir -p "$ARTIFACTS"
rm -f "$OUT"
hdiutil create -volname "Avelra" -srcfolder "$TREE" -ov -format UDZO "$OUT"
MANIFESTS="$RELEASE_DIR/install-manifests"
mkdir -p "$MANIFESTS"
python3 "$ROOT/scripts/release/install_manifest.py" \
  --source dmg --artifact "$OUT" --root "$TREE" --version "$BUILD_VERSION" --build-id "${AVELRA_BUILD_ID:-}" --base-version "$VERSION" --channel pre-release \
  --target "$TARGET" --commit "$(git rev-parse HEAD)" \
  --install-root-kind prefix --package-manager archive --package-arch "$TARGET" \
  --output "$MANIFESTS/dmg.json"

hash="$(shasum -a 256 "$OUT" | awk '{print $1}')"
printf '%s  %s\n' "$hash" "artifacts/$(basename "$OUT")" >> "$RELEASE_DIR/SHA256SUMS"
if [[ -f "$MANIFESTS/dmg.json" ]]; then
  mhash="$(shasum -a 256 "$MANIFESTS/dmg.json" | awk '{print $1}')"
  printf '%s  install-manifests/dmg.json\n' "$mhash" >> "$RELEASE_DIR/SHA256SUMS"
fi
echo "installer: $OUT"
