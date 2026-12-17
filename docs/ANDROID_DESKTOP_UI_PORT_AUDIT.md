# Desktop Views on Android: source audit

This audit records source-level facts relevant to running Chromium's existing desktop browser UI on Android.

## Confirmed blockers

### 1. Desktop frame target has a hard Android assertion

`chrome/browser/ui/views/frame/BUILD.gn` begins with:

```gn
assert(!is_android)
```

This is a hard build-time prohibition. Setting `is_desktop_android` does not change the meaning of `is_android` and cannot bypass this assertion.

### 2. The desktop frame implementation is a real Views browser window

`chrome/browser/ui/views/frame/browser_view.cc` implements `BrowserView` as a `views::ClientView` and assembles the desktop browser surface from existing Views components. The source includes the desktop tab strip, toolbar, location bar, side panel, tab-modal UI and frame/layout components. This is the code path to preserve, not recreate in an Android-specific web page.

### 3. A GN assertion is not the only porting work

Allowing the target to pass GN generation would not make the desktop window work. The frame and widget stack has platform assumptions around native window ownership, activation/focus, non-client frame behavior, resizing, display metrics/insets, drag-and-drop, capture, accessibility and lifecycle. Each dependency must be compiled and tested against an Android host implementation.

## Implementation strategy

- Keep `BrowserView` and the desktop Views controls as the content/UI layer.
- Introduce or complete an Android desktop window host at the Views/widget platform boundary; do not replace the desktop toolbar with the mobile `ToolbarManager` UI.
- Use `is_desktop_android` for the new form factor policy, but use `is_android` only where the underlying platform is genuinely Android.
- Split platform-specific sources and dependencies in GN rather than globally enabling every desktop target on Android.
- Preserve desktop pointer and keyboard behavior while integrating Android touch, stylus, IME, system back and activity/surface lifecycle.
- Keep extension parity as a separate workstream after the desktop window and browser UI can launch reliably.

## Acceptance tests

1. Desktop browser frame, tab strip, toolbar, omnibox and bookmark bar render.
2. Mouse pointer, right-click, wheel, keyboard shortcuts and tab dragging work.
3. Touch and stylus input work without converting the desktop UI to mobile UI.
4. Rotation, density changes, insets and resizable windows relayout correctly.
5. Activity pause/resume and process recreation do not corrupt browser state.
6. GPU compositing and video rendering work on ARM64 Android hardware.
7. Build artifacts are installed and launched on a physical tablet.

## Current verification boundary

The source observations above are based on the current upstream `main` tree. The repository's lightweight workflow validates helper syntax only. No successful desktop-Views Android build or physical-device test has yet been performed. Do not claim otherwise.