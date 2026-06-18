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

/// All visual + behavioural settings used to render the banner.
public struct BannerConfig: Codable, Equatable, Sendable {
    public var title: String
    public var message: String
    public var acceptText: String
    public var rejectText: String
    public var settingsText: String
    public var saveText: String

    public var layout: BannerLayout
    public var showReject: Bool
    public var showSettings: Bool
    public var showPoweredBy: Bool
    public var respectGpc: Bool

    public var primaryColor: ColorRGB
    public var primaryTextColor: ColorRGB
    public var backgroundColor: ColorRGB
    public var backgroundDarkColor: ColorRGB
    public var textColor: ColorRGB
    public var textDarkColor: ColorRGB

    public init(
        title: String = "We use cookies",
        message: String = "We use cookies to make this app work and improve your experience.",
        acceptText: String = "Accept all",
        rejectText: String = "Reject all",
        settingsText: String = "Customize",
        saveText: String = "Save preferences",
        layout: BannerLayout = .modal,    // TV default: modal so it's hard to miss
        showReject: Bool = true,
        showSettings: Bool = false,        // simpler on TV remote; toggle in v0.2
        showPoweredBy: Bool = true,
        respectGpc: Bool = true,
        primaryColor: ColorRGB = .init(r: 21, g: 23, b: 28),     // Cookie Panda monochrome (#15171C)
        primaryTextColor: ColorRGB = .init(r: 255, g: 255, b: 255),
        backgroundColor: ColorRGB = .init(r: 255, g: 255, b: 255),
        backgroundDarkColor: ColorRGB = .init(r: 21, g: 23, b: 28),
        textColor: ColorRGB = .init(r: 10, g: 10, b: 12),
        textDarkColor: ColorRGB = .init(r: 250, g: 250, b: 250)
    ) {
        self.title = title
        self.message = message
        self.acceptText = acceptText
        self.rejectText = rejectText
        self.settingsText = settingsText
        self.saveText = saveText
        self.layout = layout
        self.showReject = showReject
        self.showSettings = showSettings
        self.showPoweredBy = showPoweredBy
        self.respectGpc = respectGpc
        self.primaryColor = primaryColor
        self.primaryTextColor = primaryTextColor
        self.backgroundColor = backgroundColor
        self.backgroundDarkColor = backgroundDarkColor
        self.textColor = textColor
        self.textDarkColor = textDarkColor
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
