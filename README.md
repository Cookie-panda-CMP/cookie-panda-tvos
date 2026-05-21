# CookiePanda (tvOS)

Consent banner for **Apple TV apps (tvOS 16+)** and iOS 15+. Swift Package, SwiftUI, no third-party dependencies.

## Install

Xcode → **File ▸ Add Packages…** → paste this repo's URL, target `sdks/tvos/CookiePanda`.

Or in `Package.swift`:

```swift
.package(url: "https://github.com/IntegratedUnits/cookie-panda.git", from: "0.1.0")
```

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
          token: "cp_xxx_your_app_token",
          apiBaseUrl: URL(string: "https://edge.cookiepanda.example.com")!
        )
    }
  }
}
```

That's the integration. On first launch the banner appears as a centered modal (the right interaction for a TV remote — large focusable buttons, focus rings come for free from SwiftUI). After the user picks Accept or Reject:

- Consent is stored in `UserDefaults.standard` under our own key + the IAB-mandated keys (`IABTCF_CmpSdkID`, `IABTCF_TCString`, `IABTCF_PurposeConsents`, `IABTCF_gdprApplies`, …) — most tvOS ad SDKs read those automatically.
- The choice is posted to your edge service (`POST /v1/consents` with `source: "tvos"`).
- The banner stays hidden on subsequent launches.

## Languages built in

`en`, `de`, `fr`, `es`, `it`, `nl`, `pt`, `pl`, `ja`, `ar`. Customer-managed overrides in the designer take priority. Anything else falls back to English.

Override the locale per-launch:

```swift
.cookiePanda(
  token: "cp_xxx",
  apiBaseUrl: ...,
  locale: "fr"
)
```

## API surface

| Type | Notes |
|------|-------|
| `View.cookiePanda(...)` | The integration entry point |
| `ConsentCategories` | `acceptAll`, `necessaryOnly`, plus the four bool fields |
| `BannerConfig` | The rendered banner — fetched from `/v1/config/{token}` and merged with translations |
| `CookiePandaStorage` | Direct read/write to UserDefaults if you need it |
| `CookiePandaAPI` | Bare HTTP client; the modifier uses it internally |

## What's NOT in v0.1

- **No "Customize" detail view** — the banner only has Accept / Reject. Per-category toggles land in v0.2 (TV remote ergonomics need care).
- **TC string is a stub** — full IAB TCF v2.2 client encoder ports from `sdks/web/src/tcf/encoder.ts` in v0.2.
- **No IDFA collection / ATT prompt** — system-level concern; up to the host app.
- **No iOS Live Activities / Dynamic Island integration** — out of scope.

## Roadmap

- v0.1 — banner, modal layout, 10-lang i18n, IABTCF storage, edge-go API ← here
- v0.2 — TCF v2.2 client encoder, Customize view, IDFA-aware subject_id
- v0.3 — IAB GPP (USNAT, etc.) for US-state apps
- v0.4 — Per-vendor opt-out view
