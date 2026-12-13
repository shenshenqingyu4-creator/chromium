#!/usr/bin/env bash
set -euo pipefail

# Build Chromium's experimental Desktop Android target for ARM64.
# Run from the Chromium source root after syncing deps and running hooks.

OUT_DIR="${OUT_DIR:-out/AndroidDesktop}"
JOBS="${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}"

if [[ ! -f "build/config/BUILDCONFIG.gn" ]]; then
  echo "ERROR: run this script from the Chromium source root." >&2
  exit 2
fi

if ! command -v gn >/dev/null 2>&1; then
  echo "ERROR: gn is not on PATH. Enter the Chromium depot_tools environment." >&2
  exit 2
fi

if ! command -v autoninja >/dev/null 2>&1; then
  echo "ERROR: autoninja is not on PATH. Enter the Chromium depot_tools environment." >&2
  exit 2
fi

mkdir -p "$OUT_DIR"
cat > "$OUT_DIR/args.gn" <<'GN_ARGS'
target_os = "android"
target_cpu = "arm64"
is_desktop_android = true
is_official_build = false
debuggable_apks = true
symbol_level = 0
use_remoteexec = false
GN_ARGS

echo "Generating $OUT_DIR for ARM64 Desktop Android..."
gn gen "$OUT_DIR"

echo "Building chrome_public_apk with $JOBS jobs..."
autoninja -C "$OUT_DIR" -j "$JOBS" chrome_public_apk

APK="$OUT_DIR/apks/ChromePublic.apk"
if [[ ! -s "$APK" ]]; then
  echo "ERROR: build completed but expected APK was not found: $APK" >&2
  exit 1
fi

echo "Build successful: $APK"
if [[ "${INSTALL:-0}" == "1" ]]; then
  if ! command -v adb >/dev/null 2>&1; then
    echo "ERROR: INSTALL=1 requested but adb is not on PATH." >&2
    exit 2
  fi
  adb install -r "$APK"
fi
