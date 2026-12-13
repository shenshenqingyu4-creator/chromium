# Android Desktop Port: Native Surface and Aura Boundary Audit

## Purpose

This audit narrows the implementation boundary for the first real desktop-Views window on Android. It is based on the current upstream Chromium source tree and is intended to prevent a false shortcut: treating Android's existing content compositor as though it were already an Aura desktop window host.

## Findings

### 1. Android's existing window objects are not an Aura host

The Android UI layer exposes:

- `ui::WindowAndroid`: an Activity-associated window object. It can attach/detach a `WindowAndroidCompositor`, receives Activity visibility/stopped/started notifications, and exposes its compositor.
- `ui::WindowAndroidCompositor`: exposes a GPU surface handle, frame-sink registration, frame submission observation, animation requests, copy-output support, and presentation callbacks.
- `ui::ViewAndroid`: a Java/native view hierarchy with Android-side focus, size, hit-testing, mouse, wheel, touch, gesture, key, and drag event forwarding.

These APIs are designed around Chromium's Android view/content pipeline. They do not implement the Aura `WindowTreeHost` contract and do not themselves provide a `ui::PlatformWindow` implementation. A surface handle alone is not enough to initialize Aura's compositor, dispatch Aura events, or provide Views native-widget lifecycle.

A further type-level distinction matters: `gfx::AcceleratedWidget` is `ANativeWindow*` on Android, while `WindowAndroidCompositor::GetSurfaceHandle()` returns `gpu::SurfaceHandle`. The Android host must establish the correct native-window ownership/reference lifetime and cannot assume these two handles are interchangeable merely because both identify a presentation surface.

### 2. The generic desktop Views host depends on the platform-window abstraction

The generic `views::DesktopWindowTreeHostPlatform` derives from both `aura::WindowTreeHostPlatform` and `views::DesktopWindowTreeHost`. The Aura platform host delegates native-window creation to `ui::PlatformWindow` (normally through Ozone) and receives native bounds, activation, input, capture, cursor, and lifecycle callbacks through `ui::PlatformWindowDelegate`.

The generic desktop host factory returns this implementation on non-Linux/non-ChromeOS builds. Linux and ChromeOS select their own host implementation. Simply enabling `toolkit_views` on Android would therefore not supply the missing Android `PlatformWindow` or its factory.

### 3. No existing Android Aura desktop host was found in the inspected upstream paths

The source search found no `ui/ozone/platform/android` implementation, no `ui/platform_window/android` implementation, and no `WindowTreeHostAndroid` implementation in the inspected Chromium tree. Android's content-shell platform delegate is a separate Android windowing path; it is not an Aura desktop host and cannot be treated as one.

This is a source-tree finding, not a claim that no downstream Chromium fork has ever implemented such a layer.

### 4. The Chrome browser host factory is an additional independent integration point

`BrowserNativeWidgetAura::InitNativeWidget()` creates a Chrome-specific `BrowserDesktopWindowTreeHost` and passes its `views::DesktopWindowTreeHost` implementation into `DesktopNativeWidgetAura`. The general desktop Views host factory is also used by desktop widgets. Android therefore needs both factory paths, not merely an Aura root host.

## Implementation decision

The shortest viable architecture is a dedicated Android desktop host adapter:

1. Use an Android Activity-owned Java View / Surface as the native window and lifecycle owner.
2. Add a native host object that binds that surface and `ui::WindowAndroid` lifecycle to an Aura `WindowTreeHost` implementation.
3. Define the compositor bridge explicitly. Do not assume `WindowAndroidCompositor::GetSurfaceHandle()` makes an Aura compositor automatically work; verify frame-sink ownership, surface lifetime, begin-frame scheduling, resize synchronization, and presentation feedback.
4. Translate Android mouse, wheel, keyboard, stylus, touch, focus, and IME events into Chromium UI events, preserving desktop pointer semantics where hardware supports them.
5. Implement the general Views desktop host factory and Chrome's BrowserDesktopWindowTreeHost factory using the Android adapter.
6. Only then enable the narrow Android desktop-Views GN dependency closure and compile the actual BrowserView/frame/tab-strip targets.

## Why the Linux host is not a quick copy

The Linux desktop host is not a platform-neutral template. It includes Linux UI integration, Ozone platform-window behavior, window-manager state, X11/Wayland-specific frame insets, decoration and drag-loop behavior, optional DBus integration, and Linux native theme handling. Copying it into Android would import assumptions that Android does not provide.

The reusable part is the platform-independent desktop widget/Views logic above the host boundary, not the Linux native-window implementation.

## First acceptance milestone

A single Activity-backed Android window must create the actual desktop `BrowserView` through the existing Chrome browser widget path, display the desktop tab strip and toolbar, accept mouse and keyboard input, and survive Activity pause/resume and surface recreation. No desktop UI port claim should be made before this is built and exercised on an Android device.
