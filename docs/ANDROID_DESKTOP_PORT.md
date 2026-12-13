# Android Desktop Chromium Port

Goal: build upstream Chromium for Android with `is_desktop_android = true`.
This uses Chromium's native browser code, not Android WebView.

Target: ARM64 Android tablet, Android 16, Qualcomm Adreno 735.

## Upstream status

Chromium documents `is_desktop_android` as configuring Chrome for Android
for a desktop form factor. The upstream tree also has an
`android-desktop-arm64` CI builder. This target remains experimental and
does not guarantee full desktop Chrome parity.

Extension support is incomplete: upstream Desktop Android extension code
contains stubs and TODOs for APIs not yet supported. Validate each required API;
do not assume full Chrome Web Store compatibility.

## Host requirements

Use Chromium's official Android build instructions:
https://chromium.googlesource.com/chromium/src/+/main/docs/android_build_instructions.md

The documented baseline is Linux x86-64, at least 8 GB RAM (16 GB+ recommended),
and at least 100 GB free disk. A standard GitHub-hosted runner is not suitable
for building this very large source tree with its default disk allocation.

## Development GN args

```gn
target_os = "android"
target_cpu = "arm64"
is_desktop_android = true
is_official_build = false
debuggable_apks = true
symbol_level = 0
use_remoteexec = false
```

## Build

After syncing Chromium dependencies and running hooks:

```sh
gn gen out/AndroidDesktop
autoninja -C out/AndroidDesktop chrome_public_apk
adb install -r out/AndroidDesktop/apks/ChromePublic.apk
```

## Porting sequence

1. Build an unmodified upstream Desktop Android APK.
2. Install and validate launch, rendering, navigation, keyboard, mouse,
   tablet resizing, multi-window and lifecycle behavior on real ARM64 hardware.
3. Implement missing desktop browser UI incrementally in Chromium itself.
4. Audit extension installation, service workers, permissions, APIs and UI.
5. Add performance and regression tests before device-specific optimizations.

A build is successful only after the APK is generated, installed and launched.
Setting the desktop GN flag alone does not prove PC-browser parity.
