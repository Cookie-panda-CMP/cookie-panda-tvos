# CookiePanda (tvOS)

Native consent management for **Apple TV (tvOS 16+)** and iOS 15+. Swift Package,
SwiftUI, zero third-party dependencies.

- Spec-valid **TC string** + **Google AC string** encoded **on-device** (byte-for-byte
  parity with the web/Flutter encoders, verified on the Apple TV simulator).
- Writes the standard **`IABTCF_*` keys** to `UserDefaults.standard` (unprefixed)
  so ad SDKs read consent.
- Full-screen **10-foot UI** with remote/D-pad focus (focused button fills),
  monochrome Cookie Panda default theme.

## Install

Swift Package Manager — add the package and depend on `CookiePanda`.

## Use

```swift
import SwiftUI
import CookiePanda

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            MyHomeView()
                .cookiePanda(
                    token: "cp_your_app_token",
                    apiBaseUrl: URL(string: "https://edge.cookiepanda.app")!
                )
        }
    }
}
```

The banner overlays on first launch; an already-decided viewer sees nothing.

## What it does

1. Fetches config (`/v1/config/{token}?platform=tv`); falls back to the
   monochrome default offline.
2. In a TCF jurisdiction, fetches the GVL + edge ATP list to disclose vendors +
   Google ad partners.
3. On Accept-all / Reject-all, builds the TC + AC string on-device, writes the
   `IABTCF_*` keys, and `POST`s consent (`app_token`, `tcf_string`, `gac_string`,
   `source: ctv`).

## API

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:onChange:)`

| Param | Default | Notes |
|-------|---------|-------|
| `token` | required | App token from the admin. |
| `apiBaseUrl` | required | Edge base URL. |
| `locale` | device | Force a short code, e.g. `"de"`. |
| `rememberDecision` | `true` | Skip if consent is already stored. |
| `onChange` | — | `(ConsentCategories) -> Void`. |

## Status

Engine parity-tested on the Apple TV simulator (`xcodebuild test`); UI builds for
tvOS. A granular "Manage options" preferences screen (per-purpose) is on the
roadmap — the first surface is Accept-all / Reject-all (consent-only, full
Reject parity).
