# Android Desktop Chromium Port

## Exact product requirement

The target is the **desktop Chromium browser UI running on Android**, not the
normal Android Chrome UI with a desktop-form-factor switch. Preserve the
existing Chromium desktop Views implementation wherever possible: browser
frame, tab strip, toolbar, omnibox, app menu, bookmarks bar, and desktop
interaction model. Adapt only the platform/window/input integration required
by Android.

Target device: ARM64 Android tablet (Adreno 735).

## Important correction to the initial build groundwork

```gn
is_desktop_android = true
``` does not, by itself, compile the desktop Views browser window.

Source inspection of the current upstream tree found a hard platform gate at
the top of `chrome/browser/ui/views/frame/BUILD.gn`:

```gn
assert(!is_android)
```

The desktop frame target therefore rejects Android before the relevant desktop
window implementation can be built. The earlier `chrome_public_apk`
helper only targets Chromium's Android browser APK; it is not evidence that
the desktop browser frame is included. Do not describe that APK as the
requested desktop UI port.

## Porting architecture

Keep the desktop browser UI and replace/adapt its platform boundary:

1. **Browser UI layer to preserve:** `BrowserView`, desktop frame layout,
   tab strip, toolbar, location bar, bookmark bar, app menu and associated
   Views controls.
2. **Window-host boundary to adapt:** desktop `BrowserFrame` /
   `views::Widget` / native-widget integration must be mapped to
   Android's window/activity and surface lifecycle. The desktop frame's
   assumptions about native window handles, activation, resizing, non-client
   frame, capture and system menus must be audited individually.
3. **Input boundary:** preserve mouse, keyboard, wheel, drag/drop and desktop
   accelerators; add Android touch, stylus, IME and back/lifecycle integration
   without replacing the desktop controls with the mobile toolbar.
4. **Rendering boundary:** use Android's supported compositor/GPU surface
   path while retaining Views layout and painting. Validate high-DPI scaling,
   density, insets, rotation and resizable-window behavior.
5. **Browser services:** retain the existing Chromium profile, navigation,
   permissions, downloads, settings and extension services where their
   platform dependencies permit it.

## Required engineering sequence

1. Map the GN target dependency closure of `chrome/browser/ui/views/frame:frame`
   and the desktop browser window targets.
2. Remove the blanket Android prohibition only after identifying and
   implementing the required platform abstractions. Do not simply delete the
   assertion: that would expose missing symbols and unsupported native-window
   assumptions rather than port them.
3. Add an Android desktop window host and lifecycle adapter, keeping
   `BrowserView` as the desktop content view.
4. Make the desktop frame, tab strip and toolbar compile under
   `is_desktop_android` with narrowly scoped platform guards.
5. Build, install and test on an ARM64 tablet. Add regression tests for mouse,
   keyboard, touch, tab dragging, window resizing, rotation, process lifecycle
   and GPU rendering.
6. Audit extensions separately; the existing Android extension adapters are
   incomplete and do not establish desktop extension parity.

## Build status and honesty criteria

The existing helper and CI workflow validate only the build script/config
syntax. They do not compile Chromium's desktop Views UI. No APK is considered
delivered until it is built, installed and launched on the target device.

A standard hosted GitHub runner is not a suitable full Chromium build host.
The source port can be developed and reviewed in this repository, but an
actual full build still requires a suitably provisioned Linux x86-64 builder
or a connected local build environment.

## Verified Android host-factory integration

A further source audit identified two platform-specific factories that must be
implemented together. `BrowserNativeWidgetAura::InitNativeWidget()` creates a
Chrome-specific `BrowserDesktopWindowTreeHost`, then passes its
`DesktopWindowTreeHost` implementation into
`DesktopNativeWidgetAura::InitNativeWidget()`. The latter also relies on the
general `DesktopWindowTreeHost::Create()` factory for ordinary desktop Views
widgets. An Android Aura host alone is therefore insufficient: both the
Chrome browser host factory and the general Views desktop host factory need
Android implementations. See
[`ANDROID_DESKTOP_HOST_FACTORY_INTEGRATION.md`](ANDROID_DESKTOP_HOST_FACTORY_INTEGRATION.md)
for the verified call chain and host contract.

The selected route remains Android Activity / `WindowAndroid` surface hosting
the real desktop Views/Aura UI. This branch still has no Android host
implementation and no desktop-UI APK.
