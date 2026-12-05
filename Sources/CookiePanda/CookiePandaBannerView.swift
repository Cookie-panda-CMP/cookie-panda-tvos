import SwiftUI

/// tvOS consent banner — design "B" (approved 12/05/2026), the same card as
/// the Roku and Android TV banners: a dimmed backdrop over the app, a centered
/// white card with the title (28pt), the layer-1 disclosure (22pt), one row of
/// 52pt pill buttons (Accept / Reject / Manage) with the vendor link flush
/// right, and "Choose on your phone" beside it behind a hairline. tvOS points
/// are 1080p pixels, so these are the Roku sizes one-to-one.
/// Focused buttons fill; unfocused ones are outlined.
public struct CookiePandaBannerView: View {
    let config: BannerConfig
    /// Disclosed GVL vendor count, interpolated into the layer-1 disclosure and
    /// the vendor link. `nil` while the GVL loads — the count clause is dropped
    /// rather than rendered as "0".
    let vendorCount: Int?
    let gvlNames: GvlNames
    let onAcceptAll: () -> Void
    let onRejectAll: () -> Void
    let onManage: () -> Void
    /// Direct, remote-focusable tap-through to the vendor list (TCF v2.2 #6).
    let onShowVendors: (() -> Void)?
    /// "Choose on your phone": the pairing code, its QR image and the labels.
    let qr: TvPairInfo?
    let qrImage: Image?
    let qrTexts: TvQrTexts?

    public init(
        config: BannerConfig,
        vendorCount: Int? = nil,
        gvlNames: GvlNames = GvlNames(),
        onAcceptAll: @escaping () -> Void,
        onRejectAll: @escaping () -> Void,
        onManage: @escaping () -> Void = {},
        onShowVendors: (() -> Void)? = nil,
        qr: TvPairInfo? = nil,
        qrImage: Image? = nil,
        qrTexts: TvQrTexts? = nil
    ) {
        self.qr = qr
        self.qrImage = qrImage
        self.qrTexts = qrTexts
        self.config = config
        self.vendorCount = vendorCount
        self.gvlNames = gvlNames
        self.onAcceptAll = onAcceptAll
        self.onRejectAll = onRejectAll
        self.onManage = onManage
        self.onShowVendors = onShowVendors
    }

    /// The layer-1 disclosure with the live vendor count filled in.
    private var message: String { Translations.render(config.message, vendorCount: vendorCount) }

    /// The Purposes / Special Features named exactly as the GVL names them, for
    /// the purposes box. `useStack: true` — purpose 1 + Stack 42, which covers
    /// purposes 2–11 exactly; ten separate names would push the buttons off a
    /// 10-foot screen. See ``Layer1Disclosure``.
    private var purposeItems: Layer1Disclosure.Items { Layer1Disclosure.items(names: gvlNames, useStack: true) }
    private var vendorsLabel: String { Translations.render(config.vendorsText, vendorCount: vendorCount) }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()

            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(config.title)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(ink)
                    // The full TCF v2.2 layer-1 disclosure, then the purposes as
                    // a list (Stack form, so it fits without scrolling).
                    Text(message)
                        .font(.system(size: 22))
                        .lineSpacing(7)
                        .foregroundStyle(ink.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 16)
                    Layer1PurposesBox(
                        items: purposeItems,
                        purposesLabel: config.purposesLabel,
                        specialFeaturesLabel: config.specialFeaturesLabel,
                        ink: ink,
                        style: .tv
                    )
                    .padding(.top, 20)

                    // One row: Accept / Reject / Manage, then the vendor link
                    // (TCF v2.2 #6 — a real Button, so it takes remote focus).
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14) {
                            actionButtons
                            Spacer(minLength: 24)
                            vendorLink
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 14) { actionButtons }
                            vendorLink
                        }
                    }
                    .padding(.top, 28)

                    if config.showPoweredBy {
                        Text("Powered by Cookie Panda")
                            .font(.system(size: 16))
                            .foregroundStyle(ink.opacity(0.4))
                            .padding(.top, 22)
                    }
                }
                .padding(.leading, 60)
                .padding(.trailing, 48)
                .padding(.vertical, 44)
                .frame(maxWidth: .infinity, alignment: .leading)

                if let qr, let qrTexts {
                    Rectangle().fill(ink.opacity(0.07)).frame(width: 2)
                    TvQrPanel(pair: qr, image: qrImage, texts: qrTexts, color: ink)
                        .padding(32)
                        .frame(width: 360)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: qr != nil && qrTexts != nil ? 1480 : 1120)
            .background(RoundedRectangle(cornerRadius: 28).fill(surface))
        }
    }

    @ViewBuilder private var actionButtons: some View {
        Button(config.acceptText, action: onAcceptAll)
            .buttonStyle(TVConsentButtonStyle(config: config))
        if config.showReject {
            Button(config.rejectText, action: onRejectAll)
                .buttonStyle(TVConsentButtonStyle(config: config))
        }
        Button(config.settingsText, action: onManage)
            .buttonStyle(TVConsentButtonStyle(config: config))
    }

    @ViewBuilder private var vendorLink: some View {
        if let onShowVendors {
            Button(vendorsLabel + "  ›", action: onShowVendors)
                .buttonStyle(TVConsentButtonStyle(config: config, link: true))
        }
    }

    private var ink: Color { config.textColor.swiftUIColor }
    private var surface: Color { config.backgroundColor.swiftUIColor }
}

/// Focus-fill button style for the 10-foot UI.
struct TVConsentButtonStyle: ButtonStyle {
    let config: BannerConfig
    /// A quiet text link that takes the filled pill only when focused.
    var link: Bool = false
    /// Light text on a dark surface (Customize) instead of the light card.
    var onDark: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        TVConsentButtonLabel(config: config, link: link, onDark: onDark, configuration: configuration)
    }
}

private struct TVConsentButtonLabel: View {
    let config: BannerConfig
    let link: Bool
    let onDark: Bool
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused

    private var ink: Color { onDark ? config.textDarkColor.swiftUIColor : config.textColor.swiftUIColor }
    private var fill: Color { onDark ? config.textDarkColor.swiftUIColor : config.primaryColor.swiftUIColor }
    private var onFill: Color { onDark ? config.backgroundDarkColor.swiftUIColor : config.primaryTextColor.swiftUIColor }

    var body: some View {
        configuration.label
            .font(.system(size: link ? 21 : 22, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, link ? 20 : 28)
            .frame(minWidth: link ? 0 : 180, minHeight: 52)
            .foregroundStyle(isFocused ? onFill : ink)
            .background(Capsule().fill(isFocused ? fill : Color.clear))
            .overlay(Capsule().stroke(isFocused || link ? Color.clear : ink.opacity(onDark ? 0.3 : 1), lineWidth: 2))
            .scaleEffect(isFocused ? 1.04 : 1)
            .animation(.easeOut(duration: 0.12), value: isFocused)
    }
}
