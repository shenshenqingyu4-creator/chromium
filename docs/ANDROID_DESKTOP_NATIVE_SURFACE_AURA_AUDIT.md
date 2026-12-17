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

There are three separate Android window/surface identities, with an important build-flag caveat:

- In the default Android build where `USE_AURA` is not defined, `gfx::NativeWindow` is `ui::WindowAndroid*` and `gfx::NativeView` is `ui::ViewAndroid*` (`ui/gfx/native_ui_types.h`). This is Chromium's Activity/view identity used by the existing Android browser pipeline.
- When `USE_AURA` is defined for the proposed desktop-Views build, `gfx::NativeWindow` instead aliases `aura::Window*`. The header's `#if defined(USE_AURA)` branch takes precedence over the Android branch. The port must account for this change rather than assuming the default Android alias remains in force.
- `gfx::AcceleratedWidget` is `ANativeWindow*` on Android. This is the native presentation target expected by the Aura compositor.
- `WindowAndroidCompositor::GetSurfaceHandle()` returns `gpu::SurfaceHandle`, an opaque GPU surface identifier.

These types are not interchangeable. The implementation must retain the `WindowAndroid` Activity/lifecycle association, obtain and reference the Java `Surface` as an `ANativeWindow` for the compositor, and manage the GPU surface handle through the Android GPU path. The `WindowAndroid` object itself is not an `ANativeWindow`.

## Existing Android Surface-to-GPU lifetime pattern

The current content compositor provides a concrete reference implementation in `content/browser/renderer_host/compositor_impl_android.cc`, in `CompositorImpl::SetSurface()`:

1. Wrap the Java `Surface` in `gl::ScopedJavaSurface`.
2. Obtain an `ANativeWindow` using `gl::ScopedANativeWindow`.
3. Keep the native-window wrapper alive in `window_`.
4. Register the Java surface with `gpu::GpuSurfaceTracker::AddSurfaceForNativeWidget()` to obtain the `gpu::SurfaceHandle`.
5. On replacement, hide/tear down the compositor first, unregister the old handle with `RemoveSurface()`, then release the old native-window wrapper and clear the handle.

This is the best in-tree Android reference for Surface lifetime and GPU surface registration. It is not directly reusable as the Aura desktop compositor: it is built around the content compositor's `cc::slim::LayerTree`, frame-sink management, and `WindowAndroidCompositor` contract. The desktop port should reuse the ownership/lifetime pattern, not transplant the content compositor wholesale.

## Android does not use the Ozone path by default

The upstream `build/config/ozone.gni` default is `use_ozone = is_chromeos || is_fuchsia || is_linux`; Android is excluded. In `ui/aura/window_tree_host_platform.cc`, the platform-window factory uses Ozone when `BUILDFLAG(IS_OZONE)`, WinWindow on Windows, and otherwise reaches `NOTIMPLEMENTED()` and returns null. Consequently, the new virtual `CreatePlatformWindow()` seam is essential for an Android desktop-host subclass: without that override, the generic Aura host cannot create an Android platform window in the default Android build.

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
