import SwiftUI

/// tvOS consent banner — a full-screen 10-foot layout (the validated Cookie
/// Panda monochrome design): dark surface, brand mark + title + message on the
/// left, large remote-navigable buttons. Focused button fills (focus_style
/// "fill"); unfocused buttons are outlined.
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

    /// The layer-1 disclosure with the live vendor count filled in, followed by
    /// the Purposes / Special Features named exactly as the GVL names them.
    ///
    /// `useStack: true` — on a 10-foot UI the ten individual purpose names overflow
    /// the notice and truncate, and a truncated list fails check #7 just as surely
    /// as a paraphrase. GVL Stack 42 covers purposes 2–11 exactly, so it restates
    /// the same disclosure in one line. See ``Layer1Disclosure``.
    private var message: String {
        let base = Translations.render(config.message, vendorCount: vendorCount)
        let purposeLine = Layer1Disclosure.line(
            names: gvlNames,
            useStack: true,
            purposesLabel: config.purposesLabel,
            specialFeaturesLabel: config.specialFeaturesLabel
        )
        return purposeLine.isEmpty ? base : base + " " + purposeLine
    }
    private var vendorsLabel: String { Translations.render(config.vendorsText, vendorCount: vendorCount) }

    public var body: some View {
        ZStack {
            config.backgroundDarkColor.swiftUIColor.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Cookie Panda brand mark — server-controlled; hidden only for a
                // paid, branding-removed tenant.
                if config.showPoweredBy {
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(light)
                            .frame(width: 36, height: 36)
                            .overlay(Image(systemName: "circle.grid.2x2.fill").font(.system(size: 18)).foregroundStyle(dark))
                        Text("Cookie Panda").font(.system(size: 22)).foregroundStyle(light.opacity(0.85))
                    }
                }

                Spacer()

                HStack(alignment: .center, spacing: 80) {
                VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(config.title)
                        .font(.system(size: 48, weight: .bold))
                        .foregroundStyle(light)
                    // The full TCF v2.2 layer-1 disclosure. Sized for the
                    // 10-foot UI, so it gets more width than the title block.
                    Text(message)
                        .font(.system(size: 24))
                        .foregroundStyle(light.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 1300, alignment: .leading)

                HStack(spacing: 24) {
                    Button(config.acceptText, action: onAcceptAll)
                        .buttonStyle(TVConsentButtonStyle(config: config))
                    if config.showReject {
                        Button(config.rejectText, action: onRejectAll)
                            .buttonStyle(TVConsentButtonStyle(config: config))
                    }
                    Button("Manage options", action: onManage)
                        .buttonStyle(TVConsentButtonStyle(config: config))
                    // TCF v2.2 policy check #6 — a direct route from layer 1 to
                    // the vendor list. A real Button, so it takes remote focus.
                    if let onShowVendors {
                        Button(vendorsLabel, action: onShowVendors)
                            .buttonStyle(TVConsentButtonStyle(config: config))
                    }
                }
                .padding(.top, 36)
                }
                if let qr, let qrTexts {
                    TvQrPanel(pair: qr, image: qrImage, texts: qrTexts, color: light)
                }
                }

                Spacer()

                HStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "av.remote").font(.system(size: 22))
                    Text("Navigate with your remote").font(.system(size: 22))
                }
                .foregroundStyle(light.opacity(0.45))
            }
            .padding(80)
        }
    }

    private var light: Color { config.textDarkColor.swiftUIColor }
    private var dark: Color { config.backgroundDarkColor.swiftUIColor }
}

/// Focus-fill button style for the 10-foot UI.
struct TVConsentButtonStyle: ButtonStyle {
    let config: BannerConfig
    func makeBody(configuration: Configuration) -> some View {
        TVConsentButtonLabel(config: config, configuration: configuration)
    }
}

private struct TVConsentButtonLabel: View {
    let config: BannerConfig
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused

    private var light: Color { config.textDarkColor.swiftUIColor }
    private var dark: Color { config.backgroundDarkColor.swiftUIColor }

    var body: some View {
        configuration.label
            .font(.system(size: 28, weight: .semibold))
            .padding(.horizontal, 44)
            .padding(.vertical, 22)
            .foregroundStyle(isFocused ? dark : light)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isFocused ? light : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isFocused ? Color.clear : light.opacity(0.3), lineWidth: 1.5)
            )
            .scaleEffect(isFocused ? 1.06 : 1)
            .animation(.easeOut(duration: 0.12), value: isFocused)
    }
}
