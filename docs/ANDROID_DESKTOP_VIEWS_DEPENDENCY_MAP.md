# Desktop Chromium UI on Android: dependency map

This document records the next layer below `BrowserView`: the GN feature gates and the Views/Aura native-window host.

## Verified upstream GN defaults

From `build/config/ui.gni`:

- `use_aura = is_win || is_linux || is_chromeos || is_fuchsia`; Android is not included by default.
- `toolkit_views = is_mac || is_win || is_linux || is_chromeos || is_fuchsia`; Android is not included by default.

From `ui/views/features.gni`:

- `enable_desktop_aura = use_aura && !is_chromeos && !is_castos`.
- Therefore the default Android configuration has neither `toolkit_views` nor `enable_desktop_aura` enabled.

From `ui/views/BUILD.gn`:

- The Views target has `assert(toolkit_views)`.
- Desktop Aura sources are conditionally compiled under `if (enable_desktop_aura)`.
- Ozone desktop host sources are selected only under the relevant Ozone/desktop-Aura conditions.

From `chrome/browser/ui/BUILD.gn`:

- `browser_tabstrip` and `browser_tabstrip_impl` are currently declared inside `if (!is_android)`.
- Desktop browser UI targets later depend on this target, so exposing the frame target alone is insufficient.

From `chrome/browser/ui/views/frame/BUILD.gn`:

- The file begins with `assert(!is_android)`.
- The desktop frame target directly depends on `//chrome/browser/ui:browser_tabstrip`.

## Native window host boundary

`DesktopNativeWidgetAura` creates a `DesktopWindowTreeHost` through the platform factory. The inspected factory implementations include Linux and Windows paths, but there is no Android desktop host implementation in this source path.

`DesktopWindowTreeHostPlatform` supplies shared Aura desktop-window behavior, but it is not by itself an Android native host. It relies on a platform `WindowTreeHost`, platform window/event integration, screen/display metrics, activation/focus, pointer capture, move/resize loops and compositor surface lifecycle.

## Consequence for the port

Do not make the following unsafe changes:

- Do not simply delete `assert(!is_android)` in the frame BUILD file.
- Do not globally force `toolkit_views = true`, `use_aura = true` or `enable_desktop_aura = true` and assume the build is ported.
- Do not route Android to the Linux X11/Wayland host or reuse Linux native-window code on Android.
- Do not replace the desktop `BrowserView` with the Android `ToolbarManager` and call that desktop parity.

## Correct implementation order

1. Establish a dedicated Android desktop-form-factor GN policy that enables only the Views/Aura components that are genuinely portable.
2. Split `browser_tabstrip` from unrelated non-Android UI sources and make its dependency closure build on Android.
3. Implement an Android `DesktopWindowTreeHost` backed by Android's existing native window/surface and event infrastructure, or a carefully scoped adapter to the existing Android host. Preserve the `DesktopNativeWidgetAura` and `BrowserView` content path.
4. Add platform handling for activation, focus, display metrics/insets, capture, pointer/keyboard/touch input, drag-and-drop, resize and activity lifecycle.
5. Only then expose the desktop frame target and progressively resolve its Android-incompatible dependencies.
6. Build and test on an ARM64 Android device before claiming the desktop UI is running.

## Current status

This is a source dependency audit, not a completed implementation. No Android desktop window host has been added and no desktop-Views APK has been built. The existing baseline APK helper is explicitly not the requested product.