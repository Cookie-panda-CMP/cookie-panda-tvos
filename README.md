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

`.cookiePanda(token:apiBaseUrl:locale:rememberDecision:resurfaceControl:onChange:)`, and the same with a
trailing `banner:` closure for your own layer 1 (see "Your own banner" below).

| Param | Default | Notes |
|-------|---------|-------|
| `token` | required | App token from the admin. |
| `apiBaseUrl` | required | Edge base URL. |
| `locale` | device | Force a short code, e.g. `"de"`. |
| `rememberDecision` | `true` | Skip if consent is already stored. |
| `resurfaceControl` | `true` | Show the focusable "Privacy choices" pill after a decision (TCF v2.2 #31/#32). |
| `onChange` | — | `(ConsentCategories) -> Void`. |
| `banner` | — | Your own layer 1 (Enterprise). See "Your own banner". |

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

## Your own banner (Enterprise)

On the Enterprise plan (feature `custom_banner`) you can draw **layer 1** of the
consent UI yourself. Cookie Panda keeps everything else: the config, the locked
TCF notice, the purposes, the vendor count, translations, the decision (TC
string, GPP, `IABTCF_*` keys, consent record, `onChange`), layer 2 (Manage /
vendor list), "Choose on your phone" (the pairing, its polling and its waiting
screen) and the Privacy choices control.

```swift
MyHomeView()
    .cookiePanda(token: "cp_your_app_token",
                 apiBaseUrl: URL(string: "https://edge.cookiepanda.app")!) { content, actions in
        HStack(alignment: .top, spacing: 60) {
            VStack(alignment: .leading, spacing: 20) {
                Text(content.title).font(.title2.bold())
                Text(content.message)                      // in full
                ForEach(content.purposes, id: \.self) { Text("• \($0)") }
                HStack {                                   // same size, same screen
                    Button(content.acceptText, action: actions.acceptAll)
                    Button(content.rejectText, action: actions.rejectAll)
                    Button(content.customizeText, action: actions.customize)
                    if let vendors = content.vendorsText {
                        Button(vendors, action: actions.showVendors)
                    }
                }
            }
            if let qr = content.qr {                       // "Choose on your phone"
                VStack {
                    Text(qr.title)
                    qr.image?.resizable().frame(width: 200, height: 200)
                    Text(qr.hint)
                    Text(qr.code).font(.title.monospaced())
                }
            }
        }
        .onExitCommand(perform: actions.close)             // the Menu / Back button
    }
```

The closure is a `@ViewBuilder`; `CookiePandaModifier(..., banner:)` takes the
same thing as a `CustomBannerRenderer` (`(CustomBannerContent, CustomBannerActions) -> AnyView`).
Your view owns the focus: make the buttons focusable and handle Back with
`.onExitCommand`.

Your banner is used only when the loaded config says `custom_ui_allowed: true`
(the plan includes `custom_banner` and the dashboard switch is on). If the config
can't be loaded, or the flag is false, the standard banner shows and the SDK logs
one warning (`os.Logger`, subsystem `app.cookiepanda`, category `custom-banner`).
SwiftUI gives no way to catch an error thrown while your view is drawn, so the
SDK can't fall back if your view breaks: test it.

`CustomBannerContent`

| Field | Type | Meaning |
|---|---|---|
| `title` | `String` | Localized title |
| `message` | `String` | The layer-1 notice. Under the TCF it is the locked, certified text with the vendor count filled in. Show it in full. |
| `tcf` | `Bool` | The IAB TCF applies (EU / EEA / UK / CH) |
| `purposesLabel` | `String` | "Purposes" |
| `purposes` | `[String]` | TCF only: the purpose / Stack names exactly as the standard banner lists them. Empty otherwise. |
| `specialFeaturesLabel` | `String` | "Special features" |
| `specialFeatures` | `[String]` | TCF only: the special feature names. Empty otherwise. |
| `vendorCount` | `Int?` | Disclosed vendors; nil outside the TCF or while unknown |
| `vendorsText` | `String?` | "See our 12 partners"; nil when there is no vendor list |
| `acceptText`, `rejectText`, `customizeText` | `String` | Button labels |
| `showReject` | `Bool` | Always true under the TCF |
| `canCustomize` | `Bool` | `customize()` opens layer 2 (always true on tvOS) |
| `reopened` | `Bool` | Shown again from Privacy choices (a decision exists) |
| `colors` | `CustomBannerColors` | `primary`, `primaryText`, `background`, `text` (`ColorRGB`, `.swiftUIColor`), as the standard TV banner draws them |
| `locale` | `String` | Language of the copy ("en", "de", …) |
| `qr` | `CustomBannerQr?` | "Choose on your phone"; nil while there is no code. `imageUrl` (the QR PNG the edge renders), `url` (the page the QR code opens), `entryUrl` (to type by hand), `code` ("XE8 XQG"), `title`, `hint` (localized), `image` (the PNG, already downloaded). A renewed code arrives as new content. |

`CustomBannerActions`

| Action | What it does |
|---|---|
| `acceptAll()` | Same as the standard Accept all |
| `rejectAll()` | Same as the standard Reject all |
| `customize()` | Opens the SDK's layer 2 over your layer 1; closing it shows your layer 1 again |
| `showVendors()` | Opens layer 2 on the vendor list (does nothing when `vendorsText` is nil) |
| `close()` | The Back button. First show: Reject all. Reopened from Privacy choices: closes and keeps the stored decision |

When the viewer scans the QR code, the SDK hides your layer 1 and shows its own
"Finish on your phone" screen, as with the standard banner; "Choose on the TV
instead" brings your layer 1 back. Every decision (remote, layer 2 or phone)
goes through the same code as the standard buttons. The consent record's user
agent ends in `(custom-ui)` when your layer 1 was on screen, so audits can tell.

**Your responsibility.** The SDK can't check what you draw, so you, the
publisher, are responsible for it:
- show `message` in full (scrolling is fine, cutting it is not);
- under the TCF, show `purposes` (and `specialFeatures`) and the vendor link (`vendorsText` → `showVendors()`);
- Accept all and Reject all equally prominent (same size and weight) on the same screen;
- Customize reachable from layer 1;
- nothing pre-selected, and nothing decided on focus alone (only a press decides).

No "Powered by Cookie Panda" is needed on your banner.

## Status

Engine parity-tested on the Apple TV simulator (`xcodebuild test`); UI builds for
tvOS. A granular "Manage options" preferences screen (per-purpose) is on the
roadmap — the first surface is Accept-all / Reject-all (consent-only, full
Reject parity).
