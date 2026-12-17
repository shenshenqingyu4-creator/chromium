# Android Desktop Chromium: Verified Host Integration Plan

## Decision

Use the Android Activity / WindowAndroid surface as the native presentation and lifecycle boundary, while retaining Chromium's desktop Views/Aura browser UI. Do not substitute the Android Chrome toolbar, tab switcher, or WebView.

The first milestone is one Activity-backed top-level browser window rendering the real desktop BrowserView, desktop tab strip, toolbar, omnibox, and desktop menus. Detached tabs, auxiliary windows, and full desktop extension parity are later milestones.

## Verified construction path

The browser desktop widget path has two platform-specific host factories:

1. BrowserNativeWidgetAura::InitNativeWidget() in chrome/browser/ui/views/frame/browser_native_widget_aura.cc calls BrowserDesktopWindowTreeHost::CreateBrowserDesktopWindowTreeHost(...), assigns the result to params.desktop_window_tree_host, and then delegates to views::DesktopNativeWidgetAura::InitNativeWidget().
2. DesktopNativeWidgetAura::InitNativeWidget() in ui/views/widget/desktop_aura/desktop_native_widget_aura.cc uses the supplied host, or calls DesktopWindowTreeHost::Create(...) for ordinary desktop widgets. It obtains the Aura host through AsWindowTreeHost(), initializes it, and attaches the browser content window.
3. BrowserDesktopWindowTreeHost is a Chrome-specific interface whose implementation must also implement views::DesktopWindowTreeHost. Existing implementations are selected by platform-specific source files.
4. The general Views host factory is also selected by platform-specific source files. The generic platform implementation derives from aura::WindowTreeHostPlatform and ui::PlatformWindowDelegate.

Therefore the Android port must provide both an Android implementation of the Chrome browser host factory/interface and an Android implementation of the general Views desktop host factory/interface. A patch that only adds an Android Aura host but does not wire both factories will not create a functioning desktop browser window.

## Verified Aura host contract

aura::WindowTreeHost bridges a native window and the Aura root window. Its platform contract includes an event source and accelerated widget; pixel bounds; capture; screen location and coordinate conversion; cursor operations; show/hide lifecycle; native keyboard capture and keyboard layout mapping; and compositor creation, visibility, resize, and surface lifecycle.

The existing aura::WindowTreeHostPlatform obtains its native window through ui::OzonePlatform::CreatePlatformWindow() on Ozone builds or a Windows implementation on Windows. The inspected Android UI integration does not provide a desktop PlatformWindow/Aura host implementation that can simply be selected here.

## Android primitives that can be reused

The Android UI layer already provides ui::WindowAndroid (an Activity-window object and root of a ViewAndroid tree), ui::ViewAndroid (a Java/native view hierarchy with focus, sizing, layers, and event forwarding), and ui::WindowAndroidCompositor (surface handles, frame sinks, frame submission, animation, and presentation callbacks).

These are useful platform primitives, but they are not an existing adapter to aura::WindowTreeHost or views::DesktopWindowTreeHost. Attaching a Views widget to a ViewAndroid does not automatically supply Aura event dispatch, native widget semantics, or a desktop frame.

## Recommended implementation boundary

Create a dedicated Android desktop host layer rather than pretending Android is Windows or Linux:

- Android Java Activity / Android View owns the real Android surface and lifecycle.
- A native Android desktop host adapter owns or observes the associated ui::WindowAndroid and connects its surface/compositor lifecycle to Aura's compositor.
- The host converts Android mouse, wheel, keyboard, stylus, and touch input into Chromium UI events and routes them through Aura's event dispatcher.
- It implements focus, IME, density/DIP conversion, insets, visibility, cursor feedback, pointer capture/lock where supported, and Activity pause/resume/destroy behavior.
- views::DesktopNativeWidgetAura continues to own the desktop widget hierarchy.
- BrowserView and the desktop browser frame remain the actual UI; Android supplies the native host only.

The first vertical slice should support one top-level Activity-backed browser window. It should not initially claim support for native child windows, detached tab windows, system window menus, desktop window manager operations, or full desktop capture semantics. Unsupported operations must be explicitly handled, not silently faked.

## Required GN and platform wiring

The source audit established that Android defaults toolkit_views and use_aura off, desktop Aura is consequently disabled, the desktop browser frame target asserts !is_android, and the browser tab-strip target is guarded by !is_android.

The implementation must:
1. Introduce an explicit Android desktop-Views build configuration with a carefully reviewed dependency closure. Do not globally force toolkit_views or use_aura without checking platform assumptions.
2. Split platform-neutral desktop frame / BrowserView sources from OS-specific host implementations.
3. Add Android source selection for both desktop host factories.
4. Make the first supported top-level window use the Android host adapter.
5. Add compile-time checks and targeted tests for the Android host contract.
6. Build and install an APK, then verify the actual desktop BrowserView on physical Android hardware with mouse and keyboard input.

## Additional verified GN and interface blockers

The current `ui/views/BUILD.gn` only adds `desktop_window_tree_host_platform.cc`, its public header, and `window_move_client_platform.cc` under `if (is_linux || is_fuchsia)`. Android is excluded. This must be addressed before an Android subclass can reuse the shared implementation.

That source block also includes `DesktopDragDropClientOzone`, and `DesktopWindowTreeHostPlatform::CreateDragDropClient()` constructs it directly. Therefore broadening the GN condition to include Android would import an Ozone-specific drag/drop dependency. The shared host source needs a platform-neutral split or an injected Android drag/drop implementation first.

Separately, `ui::PlatformWindow` currently has 28 pure virtual methods and `ui::PlatformWindowDelegate` has 11 required callbacks. A real Android implementation must satisfy the complete contract; a native-window pointer wrapper or a stub that returns a null accelerated widget is not sufficient.

See [ANDROID_DESKTOP_PLATFORMWINDOW_CONTRACT.md](ANDROID_DESKTOP_PLATFORMWINDOW_CONTRACT.md) for the method groups, exact GN gate, and implementation order.

## Acceptance criteria

The port is not complete merely because is_desktop_android = true is set, an ordinary Android Chrome APK builds, chrome_public_apk builds without desktop Views, a desktop-like toolbar is drawn by a separate Android UI, or a documentation-only validation workflow passes.

The first real success condition is an installable Android ARM64 APK that opens a browser window containing Chromium's actual desktop Views browser frame and tab strip, with functional omnibox, tab interaction, menus, and mouse/keyboard input.

## Current implementation status

This branch currently contains source audits and build/validation scaffolding. It does not yet contain the Android Aura/Views host implementation, does not yet compile the desktop BrowserView path for Android, and has not produced or tested a desktop-UI APK. GitHub Actions currently validates the helper and documentation only; it is not a Chromium build.
