# Android Desktop Port: PlatformWindow Contract and Views GN Gate

## Verified source facts

The current upstream/fork `ui/platform_window/platform_window.h` declares 28 pure virtual methods. A concrete Android implementation must implement all of them, including:

- Window lifecycle: `Show`, `Hide`, `Close`, `IsVisible`, `PrepareForShutdown`.
- Geometry: pixel and DIP bounds getters/setters, restored bounds.
- Input ownership: capture, release capture, capture state.
- Window state: fullscreen, maximize, minimize, restore, state query, activate/deactivate.
- Frame policy: native-frame setter/getter.
- Pointer: cursor installation, cursor movement, cursor confinement.
- Metadata/constraints: title, size constraints.

The current `PlatformWindowDelegate` adds 11 pure virtual callbacks: bounds changes, damage, event dispatch, close request/closed, lost capture, accelerated-widget available/will-destroy/destroyed, activation changes, and cursor updates. The Aura host already implements this delegate, but the Android PlatformWindow must issue the callbacks in the correct order and on the correct sequence.

This is why a class that only stores an `ANativeWindow*` is not a PlatformWindow implementation. It would also be incorrect to return a null widget or silently no-op critical lifecycle methods: Aura's compositor requires a valid accelerated widget and explicit destruction/recreation notifications.

## Confirmed Views GN exclusion

In `ui/views/BUILD.gn`, the existing source selection for the generic desktop platform host is inside:

```gn
if (is_linux || is_fuchsia) {
  public += [
    "widget/desktop_aura/desktop_drag_drop_client_ozone.h",
    "widget/desktop_aura/desktop_window_tree_host_platform.h",
    "widget/desktop_aura/window_move_client_platform.h",
  ]
  sources += [
    "widget/desktop_aura/desktop_drag_drop_client_ozone.cc",
    "widget/desktop_aura/desktop_window_tree_host_platform.cc",
    "widget/desktop_aura/window_move_client_platform.cc",
  ]
}
```

Android is excluded. This is an independent blocker from the missing Android PlatformWindow. Simply adding `DesktopWindowTreeHostAndroid` will not work until the shared desktop-host source/dependency split is made explicit.

The generic host implementation also directly constructs `DesktopDragDropClientOzone` in its drag/drop factory. That is an Ozone-specific dependency and cannot be pulled into Android merely by adding `is_android` to the GN condition. The source must be split or that platform-specific behavior must be injected/overridden without importing the Ozone drag/drop implementation.

## Correct next implementation sequence

1. Split platform-neutral `DesktopWindowTreeHostPlatform` behavior from Ozone-specific drag/drop and platform helpers.
2. Add an Android-only Views host subclass/factory, preserving shared widget initialization.
3. Implement an Activity/Surface-aware Android `PlatformWindow` that satisfies the complete interface and delegate callback ordering.
4. Bind Java Surface lifecycle to `gl::ScopedJavaSurface`, `gl::ScopedANativeWindow`, and GPU surface registration; invalidate the accelerated widget before releasing the native window.
5. Add mouse, wheel, keyboard, touch, focus, IME, cursor, capture, density/DIP, insets, and lifecycle translation.
6. Add Chrome's Android `BrowserDesktopWindowTreeHost` factory and only then enable the desktop BrowserView/tab-strip source targets.
7. Compile the affected GN targets and full APK, then test on the physical Android tablet.

## Status

This document records verified blockers and the required source split. It does not claim an Android PlatformWindow or desktop browser APK exists. The current validation workflow is source-contract checking only, not a Chromium compile.
