# Official Android Desktop builder: what it actually configures

This note distinguishes Chromium's upstream `is_desktop_android` build form factor from the requested desktop browser UI port.

## Official ARM64 builder configuration

The upstream generated configuration at `infra/config/generated/builders/ci/android-desktop-arm64-official/gn-args.json` contains:

```json
{
  "debuggable_apks": false,
  "is_desktop_android": true,
  "is_official_build": true,
  "symbol_level": 2,
  "target_cpu": "arm64",
  "target_os": "android",
  "use_remoteexec": true,
  "use_siso": true
}
```

Notably, it does not override `toolkit_views` or `use_aura`.

The builder definition in `infra/config/subprojects/chromium/ci/chromium.star` selects the `android_desktop` config and builds `all` targets. The generated GN args above are the concrete resolved argument list for the official ARM64 builder.

## Consequence

`is_desktop_android = true` is an Android desktop-device/form-factor configuration, not proof that the desktop Chromium browser frame is built. The official configuration leaves the default `toolkit_views` and `use_aura` values in place; `build/config/ui.gni` defaults both off for Android. Separately, `chrome/browser/ui/views/frame/BUILD.gn` has `assert(!is_android)`, and `chrome/browser/ui/BUILD.gn` gates the desktop tab-strip target under `if (!is_android)`.

Therefore, the official Android Desktop CI builder must not be treated as a completed desktop-Chromium-UI implementation. Its successful APK/build output would not satisfy the requested desktop UI parity.

## What a real desktop UI port needs

1. An explicit Android desktop Views/Aura configuration, with the required buildflag definitions and source/dependency closure audited. Merely setting `toolkit_views=true` and `use_aura=true` is not sufficient.
2. A working Android-backed desktop `DesktopWindowTreeHost` / `aura::WindowTreeHost` integration, or an equivalent adapter that preserves the desktop `DesktopNativeWidgetAura` and `BrowserView` path.
3. A platform split for `browser_tabstrip` and the desktop frame GN targets, retaining desktop sources while excluding only truly unsupported host-specific pieces.
4. A successful compile of the desktop frame and its dependency closure, followed by a physical-device launch test.

## Verification boundary

This is a source/configuration audit. No code change in this repository currently makes the desktop frame compile on Android, and no desktop UI APK has been produced.