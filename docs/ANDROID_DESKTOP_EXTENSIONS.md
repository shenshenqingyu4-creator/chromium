# Desktop Android extension support audit

This document records the current upstream implementation boundaries for the
Desktop Android build. It is intentionally conservative: compiling extension
code is not equivalent to full desktop extension compatibility.

## Build flags

`extensions/buildflags/buildflags.gni` sets
`enable_desktop_android_extensions = is_desktop_android` and then enables
`enable_extensions_core`. Therefore, setting
`is_desktop_android = true` automatically opts into the experimental
Desktop Android extension path; a separate user GN override is not required.

The source comments explain that `enable_extensions` still gates code that
has not yet been ported to Android. The core extension runtime is included
piecemeal rather than enabling the complete Windows/macOS/Linux/ChromeOS
extension implementation.

## Confirmed incomplete areas in the current source

- `chrome/browser/extensions/chrome_extensions_browser_client_android.cc`
  explicitly describes itself as a temporary lightweight runtime used to
  bootstrap extension tests. It returns a null ProcessManagerDelegate and
  does not provide the full desktop browser-client integration.
- `chrome/browser/extensions/api/chrome_extensions_api_client_android.cc`
  contains a TODO-backed stub for USB device permission prompts and returns
  `nullptr`.
- `chrome/browser/extensions/api/tabs/tabs_event_router_platform_delegate_android.*`
  uses a temporary TabModelList observer to bridge the Tabs API while the
  cross-platform router migration is incomplete.
- Desktop capture tests and implementation still contain TODOs for missing
  desktop Android media-capture behavior.

These are concrete gaps, not a complete list of unsupported APIs.

## Porting strategy

Do not flip `enable_extensions = true` globally. That flag is explicitly
intended for full desktop platforms and would pull in code that is not yet
ported to Android, likely causing build failures or runtime assumptions that
do not hold on Android.

Instead, work incrementally:

1. Build the upstream Desktop Android target unchanged and preserve its
   baseline behavior.
2. Run the existing extension browser/API tests available for the target.
3. Inventory API namespaces and permissions that are compiled, exposed, and
   actually functional.
4. Port shared browser-independent behavior into `//extensions` where
   practical; add Android-specific adapters only where native Android
   integration is required.
5. Implement browser UI surfaces for extension install, management,
   toolbar actions, options, permissions, and developer mode.
6. Add automated tests for service worker lifecycle, content scripts,
   declarativeNetRequest, storage, tabs/windows, downloads, scripting,
   permissions, and extension update/install flows.
7. Publish a compatibility matrix only after each API has passing tests.

## Release gate

Do not label the browser as supporting "all Chrome extensions" until the
compatibility matrix and real-device tests demonstrate that claim. A
successful `chrome_public_apk` build alone proves neither extension
installation UX nor API parity.
