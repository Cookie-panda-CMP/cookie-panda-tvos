import Foundation
import SwiftUI

/// Strongly-typed consent categories. Default is necessary-only.
public struct ConsentCategories: Codable, Equatable, Sendable {
    public let necessary: Bool
    public let analytics: Bool
    public let advertising: Bool
    public let preferences: Bool

    public init(
        necessary: Bool = true,
        analytics: Bool = false,
        advertising: Bool = false,
        preferences: Bool = false
    ) {
        self.necessary = necessary
        self.analytics = analytics
        self.advertising = advertising
        self.preferences = preferences
    }

    public static let acceptAll = ConsentCategories(
        necessary: true, analytics: true, advertising: true, preferences: true
    )
    public static let necessaryOnly = ConsentCategories()
}

public enum BannerLayout: String, Codable, Sendable {
    case bottomBar = "bottom-bar"
    case topBar    = "top-bar"
    case modal
    case corner
}

/// `behavior.tv_layout`: where the 10-foot banner sits. Anything unknown is the card.
public enum TvLayout: String, Codable, Sendable, CaseIterable {
    /// Centered card over the dimmed app (design "B", the default).
    case card
    /// Docked to the bottom edge, full width; the buttons stacked on the right.
    case panel
    /// Down the right side, full height; the QR code at the bottom.
    case drawer
    /// A slim strip along the bottom. Never with TCF: see ``resolved(tcfApplies:)``.
    case bar
    /// The whole screen, in the banner's background color.
    case full

    /// Parses `behavior.tv_layout`; a missing or unknown value is `.card`.
    public init(setting value: Any?) {
        self = (value as? String).flatMap(TvLayout.init(rawValue:)) ?? .card
    }

    /// The layout actually drawn. The bar has no room for the full TCF layer-1
    /// notice and the purposes box, so under TCF it is shown as the panel.
    public func resolved(tcfApplies: Bool) -> TvLayout {
        tcfApplies && self == .bar ? .panel : self
    }

    /// Panel and drawer stack the buttons in a column (Up/Down move the focus).
    var stacksButtons: Bool { self == .panel || self == .drawer }
}

/// `behavior.button_shape`: the button corners; the card, purposes box, QR code
/// and layer-2 rows follow it. Anything unknown is the pill.
public enum ButtonShape: String, Codable, Sendable, CaseIterable {
    case pill
    case rounded
    case square

    /// Parses `behavior.button_shape`; a missing or unknown value is `.pill`.
    public init(setting value: Any?) {
        self = (value as? String).flatMap(ButtonShape.init(rawValue:)) ?? .pill
    }

    /// Corner radii in points (1080p pixels on tvOS), the same table as every TV SDK.
    public struct Radii: Equatable, Sendable {
        /// `nil` = fully round (half the button height).
        public let button: CGFloat?
        public let card: CGFloat
        public let purposesBox: CGFloat
        public let qr: CGFloat
        public let row: CGFloat
    }

    public var radii: Radii {
        switch self {
        case .pill:    return Radii(button: nil, card: 28, purposesBox: 16, qr: 10, row: 12)
        case .rounded: return Radii(button: 10, card: 16, purposesBox: 12, qr: 8, row: 10)
        case .square:  return Radii(button: 0, card: 4, purposesBox: 2, qr: 0, row: 0)
        }
    }
}

/// All visual + behavioural settings used to render the banner.
public struct BannerConfig: Codable, Equatable, Sendable {
    public var title: String
    public var message: String
    public var acceptText: String
    public var rejectText: String
    public var settingsText: String
    public var saveText: String
    /// Layer-1 tap-through to the vendor list (TCF v2.2 policy check #6).
    public var vendorsText: String
    /// Label of the floating resurface control (checks #31/#32).
    public var privacyChoicesText: String
    /// Section labels for the generated layer-1 purpose sentence (check #7).
    /// Only these labels are ours to translate — the Purpose, Stack and
    /// Special Feature names themselves must stay verbatim from the GVL.
    public var purposesLabel: String
    public var specialFeaturesLabel: String

    public var layout: BannerLayout
    public var showReject: Bool
    public var showSettings: Bool
    public var showPoweredBy: Bool
    public var respectGpc: Bool
    /// Show the floating "Privacy choices" control once a decision exists so
    /// consent can be withdrawn as easily as it was given (checks #31/#32).
    /// Hosts that surface their own settings entry can turn this off.
    public var showResurfaceControl: Bool

    public var primaryColor: ColorRGB
    public var primaryTextColor: ColorRGB
    public var backgroundColor: ColorRGB
    public var backgroundDarkColor: ColorRGB
    public var textColor: ColorRGB
    public var textDarkColor: ColorRGB

    /// `behavior.tv_layout` (already resolved for TCF by the SDK: bar → panel).
    public var tvLayout: TvLayout
    /// `behavior.button_shape`.
    public var buttonShape: ButtonShape

    public init(
        title: String = "We use cookies",
        // TCF v2.2 layer-1 disclosure — see Translations.defaults["en"].
        message: String = Translations.defaults["en"]!["message"]!,
        acceptText: String = "Accept all",
        rejectText: String = "Reject all",
        settingsText: String = "Customize",
        saveText: String = "Save preferences",
        vendorsText: String = "See our [[{vendors} ]]partners",
        privacyChoicesText: String = "Privacy choices",
        purposesLabel: String = "Purposes",
        specialFeaturesLabel: String = "Special features",
        layout: BannerLayout = .modal,    // TV default: modal so it's hard to miss
        showReject: Bool = true,
        showSettings: Bool = false,        // simpler on TV remote; toggle in v0.2
        showPoweredBy: Bool = true,
        respectGpc: Bool = true,
        showResurfaceControl: Bool = true,
        primaryColor: ColorRGB = .init(r: 21, g: 23, b: 28),     // Cookie Panda monochrome (#15171C)
        primaryTextColor: ColorRGB = .init(r: 255, g: 255, b: 255),
        backgroundColor: ColorRGB = .init(r: 255, g: 255, b: 255),
        backgroundDarkColor: ColorRGB = .init(r: 21, g: 23, b: 28),
        textColor: ColorRGB = .init(r: 10, g: 10, b: 12),
        textDarkColor: ColorRGB = .init(r: 250, g: 250, b: 250),
        tvLayout: TvLayout = .card,
        buttonShape: ButtonShape = .pill
    ) {
        self.title = title
        self.message = message
        self.acceptText = acceptText
        self.rejectText = rejectText
        self.settingsText = settingsText
        self.saveText = saveText
        self.vendorsText = vendorsText
        self.privacyChoicesText = privacyChoicesText
        self.purposesLabel = purposesLabel
        self.specialFeaturesLabel = specialFeaturesLabel
        self.layout = layout
        self.showReject = showReject
        self.showSettings = showSettings
        self.showPoweredBy = showPoweredBy
        self.respectGpc = respectGpc
        self.showResurfaceControl = showResurfaceControl
        self.primaryColor = primaryColor
        self.primaryTextColor = primaryTextColor
        self.backgroundColor = backgroundColor
        self.backgroundDarkColor = backgroundDarkColor
        self.textColor = textColor
        self.textDarkColor = textDarkColor
        self.tvLayout = tvLayout
        self.buttonShape = buttonShape
    }
}

/// Wrapper so we can serialise colors as hex strings consistently with the
/// other SDKs (web, Flutter).
public struct ColorRGB: Codable, Equatable, Sendable {
    public let r: UInt8
    public let g: UInt8
    public let b: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8) {
        self.r = r; self.g = g; self.b = b
    }

    /// Parses "#RRGGBB"; returns fallback on bad input.
    public static func hex(_ s: String?, fallback: ColorRGB) -> ColorRGB {
        guard let s, s.hasPrefix("#"), s.count == 7,
              let v = UInt32(s.dropFirst(), radix: 16) else { return fallback }
        return ColorRGB(
            r: UInt8((v >> 16) & 0xff),
            g: UInt8((v >> 8) & 0xff),
            b: UInt8(v & 0xff)
        )
    }

    public var swiftUIColor: Color {
        Color(.sRGB,
              red: Double(r) / 255,
              green: Double(g) / 255,
              blue: Double(b) / 255,
              opacity: 1)
    }
}
