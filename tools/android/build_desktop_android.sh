#!/usr/bin/env bash
set -euo pipefail

# Build an Android ARM64 baseline APK for bring-up only.
# IMPORTANT: chrome_public_apk does NOT include the requested desktop Views
# browser frame. This script is a toolchain/platform baseline, not the port.
# Run from the Chromium source root after syncing deps and running hooks.
#
# Override JOBS for a suitably provisioned builder, e.g. JOBS=8.
# The conservative default avoids exhausting RAM on smaller build hosts.

OUT_DIR="${OUT_DIR:-out/AndroidDesktop}"
JOBS="${JOBS:-4}"

if [[ ! -f "build/config/BUILDCONFIG.gn" ]]; then
  echo "ERROR: run this script from the Chromium source root." >&2
  exit 2
fi

for tool in gn autoninja; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: $tool is not on PATH. Enter the Chromium depot_tools environment." >&2
    exit 2
  fi
done

if ! [[ "$JOBS" =~ ^[1-9][0-9]*$ ]]; then
  echo "ERROR: JOBS must be a positive integer (received: $JOBS)." >&2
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

echo "Generating ARM64 Android baseline config (not desktop-UI parity) in $OUT_DIR..."
gn gen "$OUT_DIR"

echo "Building the stock Android chrome_public_apk baseline with $JOBS jobs..."
autoninja -C "$OUT_DIR" -j "$JOBS" chrome_public_apk

APK="$OUT_DIR/apks/ChromePublic.apk"
if [[ ! -s "$APK" ]]; then
  echo "ERROR: build completed but expected APK was not found: $APK" >&2
  exit 1
fi

echo "Baseline APK built: $APK"
echo "NOTICE: this is not yet the desktop Chromium UI port."
if [[ "${INSTALL:-0}" == "1" ]]; then
  if ! command -v adb >/dev/null 2>&1; then
    echo "ERROR: INSTALL=1 requested but adb is not on PATH." >&2
    exit 2
  fi
  adb install -r "$APK"
fi
