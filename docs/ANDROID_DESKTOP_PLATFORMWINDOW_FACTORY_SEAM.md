# Android Desktop Host: PlatformWindow Injection Seam

## Implemented source change

The Android desktop host needs to provide a `ui::PlatformWindow` backed by an Activity-owned Android surface. The shared Aura implementation already has the correct lifecycle for setting up the compositor and host, but its platform-window creation method was not overridable.

This branch makes `aura::WindowTreeHostPlatform::CreatePlatformWindow()` virtual. The existing `CreateAndSetPlatformWindow()` continues to own the initialization sequence, including caching the initial pixel size before native-window creation. A platform-specific subclass of `views::DesktopWindowTreeHostPlatform` can now override only the native-window factory while retaining the shared desktop host implementation.

The dispatch chain is:

1. `DesktopWindowTreeHostPlatform::Init()` builds `PlatformWindowInitProperties` from the Views widget parameters.
2. It calls `CreateAndSetPlatformWindow()`.
3. `CreateAndSetPlatformWindow()` calls the now-virtual `CreatePlatformWindow()`.
4. An Android subclass can create an Activity/Surface-backed `ui::PlatformWindow`; other platforms retain the existing Ozone/Win implementation.
5. The unchanged desktop host initialization then creates the compositor, calls `InitHost()`, and attaches the normal Views/Aura widget hierarchy.

## Why this seam matters

This avoids replacing or copying the large shared `DesktopWindowTreeHostPlatform` implementation. It also preserves its initialization ordering and size bookkeeping. The Android implementation can focus on native-surface ownership and event translation rather than reimplementing desktop widget behavior.

## Remaining implementation

This is a real C++ extensibility change, not a completed Android host. The branch still needs:

- An Android `ui::PlatformWindow` implementation backed by the Activity's native surface.
- Correct accelerated-widget/surface lifetime handling across Activity pause/resume and surface recreation.
- Android mouse, wheel, keyboard, touch, focus, capture, cursor, and IME event dispatch.
- A `DesktopWindowTreeHostPlatform` Android subclass overriding the factory.
- The Chrome `BrowserDesktopWindowTreeHost` implementation and Android GN source selection.
- A full Chromium compile and on-device verification.

The virtual factory seam alone does not make Android's existing `WindowAndroidCompositor` interchangeable with Aura's compositor. Frame-sink ownership, surface lifetime, begin-frame scheduling, and presentation feedback still require an explicit implementation.
