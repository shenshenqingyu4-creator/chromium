# Android host design for Chromium desktop Views

This is the proposed platform adapter design for the desktop UI port. It is based on existing Android UI primitives in the Chromium tree; it is not yet an implementation.

## Existing Android primitives confirmed in upstream source

- `ui/android/window_android.h` exposes `WindowAndroid`, observer registration, compositor attach/detach, display information, activity visibility/lifecycle callbacks and pointer-lock/keyboard-capture APIs.
- `ui/android/window_android_compositor.h` exposes the Android surface handle and compositor lifetime/presentation integration.
- `ui/android/view_android.h` exposes Android view observers and touch-event forwarding.
- `ui/android/BUILD.gn` is Android-only (`assert(is_android)`) and builds the platform integration library.

These APIs are the right Android-side integration points to investigate. They are not a ready-made Views `NativeWidget` or Aura `WindowTreeHost`.

## Proposed bridge (not yet implemented)

Android Java Activity / View
  -> existing `ui::WindowAndroid` and `ui::ViewAndroid`
  -> new Android desktop host adapter
  -> Aura `WindowTreeHost` / `aura::Window` event and compositor integration
  -> existing `views::DesktopNativeWidgetAura`
  -> existing desktop `BrowserView` and desktop Views controls

The host adapter must own the mapping between Android surface lifecycle and the Aura host lifecycle. It must not create a fake X11/Wayland window or pretend Android has a Linux native window handle.

## Responsibilities of the adapter

1. Surface/compositor: attach and detach in response to `WindowAndroid` compositor callbacks; expose a valid surface handle; coordinate frame submission and teardown without use-after-free.
2. Lifecycle: handle activity stop/start, visibility changes, rotation and display changes; suspend/resume compositor work safely.
3. Geometry: convert Android physical pixels, density-independent pixels, display rotation and system insets into Views/Aura screen and client bounds.
4. Input: translate mouse, wheel, keyboard, stylus and touch events into Chromium UI events; preserve desktop pointer semantics and keyboard accelerators while allowing touch interaction.
5. Focus and IME: map Android focus and soft-keyboard state into Views focus management and Chromium text input/IME interfaces.
6. Window behavior: provide a single top-level desktop browser window initially; implement maximize/restore/fullscreen and resizable freeform-window behavior where Android windowing supports it. Defer multi-window child dialogs until the root host is stable.
7. Accessibility: connect the Views accessibility tree to Android accessibility without bypassing existing Chromium accessibility infrastructure.

## First viable milestone

Do not start by porting every desktop window feature. First target one resizable top-level browser window hosted by an Android Activity, with desktop `BrowserView` as its content. Prove that the surface attaches, the Aura/Views compositor paints, the desktop tab strip and toolbar lay out, and mouse/keyboard/touch input reaches the correct Views controls. Add child windows, menus, drag-and-drop and advanced desktop window behavior only after that vertical slice works.

## Engineering caution

The Android primitives listed above are primarily designed around Android's existing content/view integration. Connecting them to Aura/Views requires a real adapter and careful ownership/lifecycle design. Reusing class names or toggling GN flags does not provide this bridge. No code in this document should be treated as a completed host implementation.