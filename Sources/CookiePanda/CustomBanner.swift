import Foundation
import SwiftUI
import os

// Your own banner (Enterprise, feature `custom_banner`).
//
// The app draws layer 1 itself; the SDK hands it the text it must show and the
// actions, and keeps everything else: the config, the locked TCF notice, the
// purposes list, the vendor count, translations, the decision (TC string, GPP,
// storage, consent record, onChange), layer 2, the "Choose on your phone"
// pairing and its waiting screen, and the Privacy choices control.
//
// Used only when the app passes a `banner:` renderer to `.cookiePanda(...)`
// AND `/v1/config` says `custom_ui_allowed: true` (the tenant has
// custom_banner and has not switched it off in the dashboard). Otherwise the
// standard banner shows and one warning is logged.

/// The dashboard colors, as the standard TV banner draws them.
public struct CustomBannerColors: Equatable, Sendable {
    public let primary: ColorRGB
    public let primaryText: ColorRGB
    public let background: ColorRGB
    public let text: ColorRGB

    public init(primary: ColorRGB, primaryText: ColorRGB, background: ColorRGB, text: ColorRGB) {
        self.primary = primary
        self.primaryText = primaryText
        self.background = background
        self.text = text
    }
}

/// "Choose on your phone": the pairing code the standard banner shows beside
/// its buttons. Renews every ten minutes; `content.qr` then carries the new one.
public struct CustomBannerQr: Equatable {
    /// URL of the QR code image (PNG rendered by the edge).
    public let imageUrl: String
    /// The page the QR code opens, for apps that draw the code themselves.
    public let url: String
    /// Host + path to type by hand, e.g. "edge.cookiepanda.app/tv".
    public let entryUrl: String
    /// The short code, formatted for display ("XE8 XQG").
    public let code: String
    /// Localized "Choose on your phone".
    public let title: String
    /// Localized hint with `entryUrl` filled in.
    public let hint: String
    /// The QR image the SDK already downloaded (nil until it arrives).
    public let image: Image?

    public init(imageUrl: String, url: String, entryUrl: String, code: String,
                title: String, hint: String, image: Image? = nil) {
        self.imageUrl = imageUrl
        self.url = url
        self.entryUrl = entryUrl
        self.code = code
        self.title = title
        self.hint = hint
        self.image = image
    }

    /// `image` is left out: SwiftUI images can't be compared.
    public static func == (a: CustomBannerQr, b: CustomBannerQr) -> Bool {
        a.imageUrl == b.imageUrl && a.url == b.url && a.entryUrl == b.entryUrl
            && a.code == b.code && a.title == b.title && a.hint == b.hint
    }

    /// nil while there is no code.
    static func make(pair: TvPairInfo?, texts: TvQrTexts?, image: Image?) -> CustomBannerQr? {
        guard let pair, let texts else { return nil }
        return CustomBannerQr(
            imageUrl: pair.qrUrl, url: pair.url, entryUrl: pair.entryUrl, code: pair.displayCode,
            title: texts.qrTitle, hint: texts.qrHint.replacingOccurrences(of: "{url}", with: pair.entryUrl),
            image: image)
    }
}

/// Everything a custom layer 1 must show — exactly the text the standard
/// banner shows.
public struct CustomBannerContent: Equatable {
    /// Localized title.
    public let title: String
    /// The layer-1 notice. Under the IAB TCF it is the locked, certified
    /// disclosure with the vendor count already filled in. Show it in full.
    public let message: String
    /// The IAB TCF applies (EU / EEA / UK / CH).
    public let tcf: Bool
    /// e.g. "Purposes".
    public let purposesLabel: String
    /// TCF only: the layer-1 purpose / Stack names (GVL names), exactly as the
    /// standard banner lists them. Empty outside the TCF.
    public let purposes: [String]
    /// e.g. "Special features".
    public let specialFeaturesLabel: String
    /// TCF only: the special feature names. Empty outside the TCF.
    public let specialFeatures: [String]
    /// Disclosed vendors; nil outside the TCF or while the count is unknown.
    public let vendorCount: Int?
    /// "See our 12 partners"; nil when there is no vendor list to open.
    public let vendorsText: String?
    public let acceptText: String
    public let rejectText: String
    public let customizeText: String
    /// Always true under the TCF.
    public let showReject: Bool
    /// Whether `customize()` opens the SDK's layer 2. Always true on tvOS: the
    /// standard banner's Customize opens layer 2 in every region.
    public let canCustomize: Bool
    /// Shown again from Privacy choices: a decision already exists.
    public let reopened: Bool
    /// The dashboard colors.
    public let colors: CustomBannerColors
    /// Language code used for the copy ("en", "de", …).
    public let locale: String
    /// "Choose on your phone"; nil while there is no code (or `behavior.tv_qr`
    /// is off, or the edge can't be reached). When the phone scans it, the SDK
    /// hides your layer 1 and shows its own waiting screen.
    public let qr: CustomBannerQr?

    public init(
        title: String,
        message: String,
        tcf: Bool,
        purposesLabel: String = "Purposes",
        purposes: [String] = [],
        specialFeaturesLabel: String = "Special features",
        specialFeatures: [String] = [],
        vendorCount: Int? = nil,
        vendorsText: String? = nil,
        acceptText: String = "Accept all",
        rejectText: String = "Reject all",
        customizeText: String = "Customize",
        showReject: Bool = true,
        canCustomize: Bool = true,
        reopened: Bool = false,
        colors: CustomBannerColors = CustomBannerContent.defaultColors,
        locale: String = "en",
        qr: CustomBannerQr? = nil
    ) {
        self.title = title
        self.message = message
        self.tcf = tcf
        self.purposesLabel = purposesLabel
        self.purposes = purposes
        self.specialFeaturesLabel = specialFeaturesLabel
        self.specialFeatures = specialFeatures
        self.vendorCount = vendorCount
        self.vendorsText = vendorsText
        self.acceptText = acceptText
        self.rejectText = rejectText
        self.customizeText = customizeText
        self.showReject = showReject
        self.canCustomize = canCustomize
        self.reopened = reopened
        self.colors = colors
        self.locale = locale
        self.qr = qr
    }

    /// The Cookie Panda monochrome theme (for previews).
    public static let defaultColors: CustomBannerColors = {
        let c = BannerConfig()
        return CustomBannerColors(primary: c.primaryColor, primaryText: c.primaryTextColor,
                                  background: c.backgroundColor, text: c.textColor)
    }()

    /// Builds the content from the same values the standard banner uses
    /// (``CookiePandaBannerView``): the rendered notice, the GVL purpose names
    /// (purpose 1 + Stack 42) and the vendor link. Pure, so it is unit-tested.
    ///
    /// - Parameters:
    ///   - config: the localized banner config (customer copy already applied;
    ///     under the TCF the message is the locked disclosure).
    ///   - hasVendorList: the disclosed vendor list is loaded, so `showVendors()`
    ///     can open it.
    ///   - qr: the current pairing code (``CustomBannerQr/make(pair:texts:image:)``).
    static func make(
        config: BannerConfig,
        tcf: Bool,
        vendorCount: Int?,
        gvlNames: GvlNames,
        hasVendorList: Bool,
        reopened: Bool,
        locale: String,
        qr: CustomBannerQr? = nil
    ) -> CustomBannerContent {
        let count = tcf && (vendorCount ?? 0) > 0 ? vendorCount : nil
        let items = tcf ? Layer1Disclosure.items(names: gvlNames, useStack: true)
                        : Layer1Disclosure.Items(purposes: [], specialFeatures: [])
        return CustomBannerContent(
            title: config.title,
            message: Translations.render(config.message, vendorCount: count),
            tcf: tcf,
            purposesLabel: config.purposesLabel,
            purposes: items.purposes,
            specialFeaturesLabel: config.specialFeaturesLabel,
            specialFeatures: items.specialFeatures,
            vendorCount: count,
            vendorsText: hasVendorList ? Translations.render(config.vendorsText, vendorCount: count) : nil,
            acceptText: config.acceptText,
            rejectText: config.rejectText,
            customizeText: config.settingsText,
            showReject: tcf ? true : config.showReject,
            canCustomize: true,
            reopened: reopened,
            // The TV banner always draws the light pair (CookiePandaBannerView).
            colors: CustomBannerColors(
                primary: config.primaryColor,
                primaryText: config.primaryTextColor,
                background: config.backgroundColor,
                text: config.textColor
            ),
            locale: locale,
            qr: qr
        )
    }
}

/// What a custom layer 1 calls. Every decision goes through the same commit as
/// the standard buttons (TC string, GPP, storage, consent record, onChange).
public struct CustomBannerActions {
    /// Accept all — same as the standard Accept all button.
    public let acceptAll: () -> Void
    /// Reject all — same as the standard Reject all button.
    public let rejectAll: () -> Void
    /// Hide the custom layer 1 and open the SDK's layer 2. Back from layer 2
    /// shows the custom layer 1 again.
    public let customize: () -> Void
    /// Open layer 2 on the vendor list. Does nothing when `vendorsText` is nil.
    public let showVendors: () -> Void
    /// The Back (Menu) button: on first show it is Reject all; when reopened
    /// from Privacy choices it closes and keeps the stored decision. Call it
    /// from `.onExitCommand`.
    public let close: () -> Void

    public init(
        acceptAll: @escaping () -> Void,
        rejectAll: @escaping () -> Void,
        customize: @escaping () -> Void,
        showVendors: @escaping () -> Void,
        close: @escaping () -> Void
    ) {
        self.acceptAll = acceptAll
        self.rejectAll = rejectAll
        self.customize = customize
        self.showVendors = showVendors
        self.close = close
    }
}

/// The renderer the app registers: draws layer 1 from the content and calls
/// the actions. See `.cookiePanda(..., banner:)`.
public typealias CustomBannerRenderer = (CustomBannerContent, CustomBannerActions) -> AnyView

/// The rules around the custom layer 1, kept pure for the unit tests.
enum CustomBannerRules {
    static let log = Logger(subsystem: "app.cookiepanda", category: "custom-banner")
    static let notAllowedWarning =
        "custom banner needs the Enterprise plan (custom_banner) and the dashboard switch on; showing the standard banner"

    enum Mode: Equatable {
        /// No renderer registered.
        case standard
        /// Renderer registered and allowed by the config.
        case custom
        /// Renderer registered but the config was not loaded, or says no:
        /// show the standard banner and log one warning.
        case standardNotAllowed
    }

    static func mode(hasRenderer: Bool, customUIAllowed: Bool?) -> Mode {
        guard hasRenderer else { return .standard }
        return customUIAllowed == true ? .custom : .standardNotAllowed
    }

    enum CloseOutcome: Equatable {
        /// First show: Back means Reject all.
        case rejectAll
        /// Reopened from Privacy choices: hide and keep the stored decision.
        case keepDecision
    }

    static func closeOutcome(reopened: Bool) -> CloseOutcome {
        reopened ? .keepDecision : .rejectAll
    }

    /// The consent record's user agent; a decision taken while the custom
    /// layer 1 was in use says so, for audits.
    static func userAgent(_ base: String, customUI: Bool) -> String {
        customUI ? "\(base) (custom-ui)" : base
    }
}
