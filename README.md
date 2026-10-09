# CookiePanda (tvOS)

Native consent management for **Apple TV (tvOS 16+)** and iOS 15+. Swift Package,
SwiftUI, zero third-party dependencies.

- Spec-valid **TC string** + **Google AC string** encoded **on-device** (byte-for-byte
  parity with the web/Flutter encoders, verified on the Apple TV simulator).
- Writes the standard **`IABTCF_*` keys** to `UserDefaults.standard` (unprefixed)
  so ad SDKs read consent.
- **IAB GPP v1.1** string (EU `tcfeuv2`, US `usnat` + state sections) built
  on-device, identical to the web SDK, written to the **`IABGPP_*` keys**.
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
   `gpp_string`, `gpp_sid`, `source: ctv`).
4. Builds the GPP string for the viewer's jurisdiction and writes the IAB GPP
   in-app keys. EU → section 2 (mirrors the TC string); US → 7 (`usnat`) plus the
   state's section (e.g. California → `7_8`); elsewhere → no `IABGPP_*` keys.

| Key | Value |
|---|---|
| `IABGPP_HDR_Version` | `1` |
| `IABGPP_HDR_Sections` / `IABGPP_GppSID` | section ids, `_`-separated (e.g. `7_8`) |
| `IABGPP_HDR_GppString` | the full GPP string |
| `IABGPP_<id>_String` | each section's payload (e.g. `IABGPP_2_String`) |

Every `IABGPP_*` key is removed when no section applies and on
`CookiePandaStorage.reset()`.

## API

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:resurfaceControl:onChange:)`

| Param | Default | Notes |
|-------|---------|-------|
| `token` | required | App token from the admin. |
| `apiBaseUrl` | required | Edge base URL. |
| `locale` | device | Force a short code, e.g. `"de"`. |
| `rememberDecision` | `true` | Skip if consent is already stored. |
| `resurfaceControl` | `true` | Show the focusable "Privacy choices" pill after a decision (TCF v2.2 #31/#32). |
| `onChange` | — | `(ConsentCategories) -> Void`. |

### Ad-request params

Same fields as the web SDK's `CookiePanda.getAdParams()` — pass them to SSAI /
your ad server:

```swift
let p = CookiePandaSDK.getAdParams()
// p.gdpr (0/1), p.gdprConsent, p.addtlConsent, p.gpp, p.gppSid ([Int])
```

## Resurfacing the CMP (TCF v2.2 policy checks #31 / #32)

Users must be able to withdraw consent as easily as they gave it. Once a
decision exists the SDK floats a monochrome **"Privacy choices"** control that
re-opens layer 1. Turn it off with `resurfaceControl: false` and drive it from
your own settings screen instead:

```swift
Button("Privacy choices") { CookiePandaPreferences.open() }
```

`CookiePandaPreferences.open()` re-opens the consent UI on every mounted
container. It does **not** wipe the stored decision — the previous choice stays
in force until the user commits a new one. The banner's own layer-1
"See our N vendors" link (policy check #6) opens layer 2 straight on the vendor
list; the count comes from the live GVL, never a hardcoded figure.

## Status

Engine parity-tested on the Apple TV simulator (`xcodebuild test`); UI builds for
tvOS. A granular "Manage options" preferences screen (per-purpose) is on the
roadmap — the first surface is Accept-all / Reject-all (consent-only, full
Reject parity).
