import SwiftUI

/// tvOS consent banner — design "B" (approved 12/05/2026), the same card as
/// the Roku and Android TV banners: a dimmed backdrop over the app, a centered
/// white card with the title (28pt), the layer-1 disclosure (22pt), one row of
/// 52pt pill buttons (Accept / Reject / Manage) with the vendor link flush
/// right, and "Choose on your phone" beside it behind a hairline. tvOS points
/// are 1080p pixels, so these are the Roku sizes one-to-one.
/// Focused buttons fill; unfocused ones are outlined.
///
/// `behavior.tv_layout` (``BannerConfig/tvLayout``) picks where it sits: card
/// (the default), panel (bottom edge), drawer (right side), bar (slim strip,
/// never with TCF) or full (the whole screen). In panel and drawer the buttons
/// are a column: the focus engine moves Up/Down between them, and Up at the
/// first / Down at the last scrolls the notice. In bar and full, Up/Down scroll
/// the notice. `behavior.button_shape` (``BannerConfig/buttonShape``) sets the
/// button corners; the card, purposes box and QR tile follow it.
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
    /// Snapshot renders only: draw Accept all as focused (ImageRenderer has no
    /// focus engine).
    var previewFocusAccept = false

    private enum Field: Hashable { case accept, reject, manage, vendors }
    @FocusState private var focus: Field?
    @State private var lastFocusChange = Date.distantPast
    /// How far the notice is scrolled (panel, drawer, bar, full), and how far it can go.
    @State private var noticeOffset: CGFloat = 0
    @State private var noticeMaxOffset: CGFloat = 0
    @Environment(\.layoutDirection) private var layoutDirection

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

    private var radii: ButtonShape.Radii { config.buttonShape.radii }
    private var hasQr: Bool { qr != nil && qrTexts != nil }

    public var body: some View {
        layoutBody
            #if os(tvOS) || os(macOS)
            // Not on the card: it stays exactly as before (native focus only).
            .onMoveCommand(perform: config.tvLayout == .card ? nil : onMove)
            #endif
            .onChange(of: focus) { _ in lastFocusChange = Date() }
    }

    @ViewBuilder private var layoutBody: some View {
        switch config.tvLayout {
        case .card: card
        case .panel: panel
        case .drawer: drawer
        case .bar: bar
        case .full: full
        }
    }

    // MARK: - card (design "B")

    private var card: some View {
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
                        style: .tv.with(radius: radii.purposesBox)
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
                        poweredBy(size: 16).padding(.top, 22)
                    }
                }
                .padding(.leading, 60)
                .padding(.trailing, 48)
                .padding(.vertical, 44)
                .frame(maxWidth: .infinity, alignment: .leading)

                if let qr, let qrTexts {
                    Rectangle().fill(ink.opacity(0.07)).frame(width: 2)
                    TvQrPanel(pair: qr, image: qrImage, texts: qrTexts, color: ink, qrRadius: radii.qr)
                        .padding(32)
                        .frame(width: 360)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: hasQr ? 1480 : 1120)
            .background(RoundedRectangle(cornerRadius: radii.card).fill(surface))
        }
    }

    @ViewBuilder private var actionButtons: some View {
        Button(config.acceptText, action: onAcceptAll)
            .buttonStyle(TVConsentButtonStyle(config: config))
            .environment(\.cpPreviewFocused, previewFocusAccept)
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

    // MARK: - panel: docked to the bottom edge, buttons stacked on the right

    private var panel: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(alignment: .top, spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        title(28).padding(.bottom, 16)
                        scrollingNotice(size: 21, boxItem: 19, trailing: 28)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    buttonColumn
                        .frame(width: 340)
                        .padding(.leading, 48)
                        .padding(.top, 8)
                }
                .padding(EdgeInsets(top: 44, leading: 80, bottom: 52, trailing: 48))

                if let qr, let qrTexts {
                    TvQrPanel(pair: qr, image: qrImage, texts: qrTexts, color: ink, metrics: .panel, qrRadius: radii.qr)
                        .frame(maxHeight: .infinity)
                        .padding(.leading, 40)
                        .overlay(alignment: .leading) { hairline }
                        .padding(EdgeInsets(top: 44, leading: 8, bottom: 40, trailing: 60))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 500)
            .background(
                TopRoundedRectangle(radius: radii.card)
                    .fill(surface)
                    .shadow(color: .black.opacity(0.55), radius: 35, y: -24)
            )
            .overlay(alignment: .bottomLeading) {
                if config.showPoweredBy {
                    poweredBy(size: 16).padding(.leading, 80).padding(.bottom, 18)
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - drawer: down the right side, the QR code at the bottom

    private var drawer: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 0) {
                title(30).padding(.bottom, 16)
                scrollingNotice(size: 21, boxItem: 19)
                buttonColumn.padding(.top, 24)
                if config.showPoweredBy {
                    poweredBy(size: 16).padding(.top, 14)
                }
                Spacer(minLength: 20)
                if let qr, let qrTexts {
                    TvQrRow(pair: qr, image: qrImage, texts: qrTexts, color: ink, metrics: .drawer, qrRadius: radii.qr)
                        .padding(.vertical, 18)
                        .padding(.horizontal, 20)
                        .background(RoundedRectangle(cornerRadius: radii.purposesBox).fill(ink.opacity(0.06)))
                        .padding(.bottom, 20)
                }
            }
            .padding(EdgeInsets(top: 52, leading: 56, bottom: 20, trailing: 56))
            .frame(width: 720)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(
                Rectangle()
                    .fill(surface)
                    .shadow(color: .black.opacity(0.5), radius: 40, x: -30)
            )
        }
        .background(Color.black.opacity(0.35))
        .ignoresSafeArea()
    }

    // MARK: - bar: one slim row along the bottom (never with TCF)

    private var bar: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 0) {
                HStack(alignment: .center, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        title(23)
                        // At most three lines; Up/Down scroll the rest.
                        NoticeScroll(offset: noticeOffset, maxHeight: 87, maxOffset: $noticeMaxOffset) {
                            noticeText(size: 20, lineSpacing: 5)
                                .padding(.trailing, 12)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 14) {
                        rowButtons(height: 50, font: 21, linkFont: 21)
                    }
                    .fixedSize()
                    .padding(.leading, 32)
                }
                .padding(EdgeInsets(top: 24, leading: 40, bottom: 34, trailing: 44))

                if let qr, let qrTexts {
                    TvQrRow(pair: qr, image: qrImage, texts: qrTexts, color: ink, metrics: .bar, qrRadius: radii.qr)
                        .padding(.vertical, 16)
                        .padding(.leading, 24)
                        .padding(.trailing, 28)
                        .frame(width: 448)
                        .frame(maxHeight: .infinity)
                        .padding(.leading, 2)
                        .overlay(alignment: .leading) { hairline }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(
                RoundedRectangle(cornerRadius: min(radii.card, 22))
                    .fill(surface)
                    .shadow(color: .black.opacity(0.45), radius: 30, y: 20)
            )
            .overlay(alignment: .bottomLeading) {
                if config.showPoweredBy {
                    poweredBy(size: 13).padding(.leading, 40).padding(.bottom, 8)
                }
            }
            .padding(.horizontal, 60)
            .padding(.bottom, 48)
        }
        .ignoresSafeArea()
    }

    // MARK: - full: the whole screen in the banner's background color

    private var full: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                title(46).padding(.bottom, 22)
                scrollingNotice(size: 25, boxItem: 22, boxTop: 24, maxHeight: 620, trailing: 28)
                HStack(spacing: 14) {
                    rowButtons(height: 58, font: 24, linkFont: 24, linkAtEnd: true)
                }
                .padding(.top, 40)
                if config.showPoweredBy {
                    poweredBy(size: 16).padding(.top, 30)
                }
            }
            .padding(EdgeInsets(top: 60, leading: 140, bottom: 60, trailing: 110))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            if let qr, let qrTexts {
                TvQrPanel(pair: qr, image: qrImage, texts: qrTexts, color: ink, metrics: .full, qrRadius: radii.qr)
                    .frame(height: 640)
                    .padding(.leading, 80)
                    .overlay(alignment: .leading) { hairline }
                    .padding(.trailing, 140)
            }
        }
        .background(surface)
        .ignoresSafeArea()
    }

    // MARK: - shared pieces

    private func title(_ size: CGFloat) -> some View {
        Text(config.title)
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Line spacing for a ~1.5 line height, as on the card (22 pt → 7).
    private func noticeText(size: CGFloat, lineSpacing: CGFloat? = nil) -> some View {
        Text(message)
            .font(.system(size: size))
            .lineSpacing(lineSpacing ?? (size * 0.31).rounded())
            .foregroundStyle(ink.opacity(0.72))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The notice and the purposes box, clipped to the room left and scrolled
    /// with Up/Down (see ``onMove(_:)``). Takes the room before any spacer.
    private func scrollingNotice(size: CGFloat, boxItem: CGFloat, boxTop: CGFloat = 18,
                                 maxHeight: CGFloat = .infinity, trailing: CGFloat = 0) -> some View {
        NoticeScroll(offset: noticeOffset, maxHeight: maxHeight, maxOffset: $noticeMaxOffset) {
            VStack(alignment: .leading, spacing: 0) {
                noticeText(size: size)
                Layer1PurposesBox(
                    items: purposeItems,
                    purposesLabel: config.purposesLabel,
                    specialFeaturesLabel: config.specialFeaturesLabel,
                    ink: ink,
                    style: .tv.with(radius: radii.purposesBox, item: boxItem)
                )
                .padding(.top, boxTop)
            }
            .padding(.trailing, trailing)
        }
        .layoutPriority(1)
    }

    /// Panel and drawer: the buttons stacked full width, the vendor link under them.
    private var buttonColumn: some View {
        VStack(spacing: 12) {
            focusable(config.acceptText, .accept, onAcceptAll, height: 54, font: nil, fullWidth: true)
            if config.showReject {
                focusable(config.rejectText, .reject, onRejectAll, height: 54, font: nil, fullWidth: true)
            }
            focusable(config.settingsText, .manage, onManage, height: 54, font: nil, fullWidth: true)
            if let onShowVendors {
                Button(vendorsLabel + "  ›", action: onShowVendors)
                    .buttonStyle(TVConsentButtonStyle(config: config, link: true, height: 54))
                    .focused($focus, equals: .vendors)
                    .padding(.top, 4)
            }
        }
    }

    /// Bar and full: the buttons in one row; in full the vendor link sits at the end.
    @ViewBuilder private func rowButtons(height: CGFloat, font: CGFloat, linkFont: CGFloat, linkAtEnd: Bool = false) -> some View {
        focusable(config.acceptText, .accept, onAcceptAll, height: height, font: font, fullWidth: false)
        if config.showReject {
            focusable(config.rejectText, .reject, onRejectAll, height: height, font: font, fullWidth: false)
        }
        focusable(config.settingsText, .manage, onManage, height: height, font: font, fullWidth: false)
        if let onShowVendors {
            if linkAtEnd { Spacer(minLength: 24) }
            Button(vendorsLabel + "  ›", action: onShowVendors)
                .buttonStyle(TVConsentButtonStyle(config: config, link: true, height: height, fontSize: linkFont))
                .focused($focus, equals: .vendors)
        }
    }

    private func focusable(_ label: String, _ field: Field, _ action: @escaping () -> Void,
                           height: CGFloat, font: CGFloat?, fullWidth: Bool) -> some View {
        Button(label, action: action)
            .buttonStyle(TVConsentButtonStyle(config: config, height: height, fontSize: font, fullWidth: fullWidth))
            .focused($focus, equals: field)
            .environment(\.cpPreviewFocused, previewFocusAccept && field == .accept)
    }

    private var hairline: some View {
        Rectangle().fill(ink.opacity(0.16)).frame(width: 2)
    }

    private func poweredBy(size: CGFloat) -> some View {
        Text("Powered by Cookie Panda")
            .font(.system(size: size))
            .foregroundStyle(ink.opacity(0.4))
    }

    // MARK: - D-pad

    /// The buttons in focus order (the column top to bottom).
    private var focusOrder: [Field] {
        var order: [Field] = [.accept]
        if config.showReject { order.append(.reject) }
        order.append(.manage)
        if onShowVendors != nil { order.append(.vendors) }
        return order
    }

    #if os(tvOS) || os(macOS)
    /// panel / drawer: Up/Down walk the stacked buttons, and scroll the notice
    /// at the first / last one; Left/Right do nothing. bar / full: Left/Right
    /// walk the row, Up/Down scroll the notice. (The card has no handler.)
    ///
    /// The focus engine normally moves the focus itself. The press is judged a
    /// moment later: if the focus moved, the engine handled it; if not, we move
    /// it (when the engine left the press to us) or scroll at either end.
    private func onMove(_ direction: MoveCommandDirection) {
        let column = config.tvLayout.stacksButtons
        // -1 = towards the first button, +1 = towards the last; nil = scroll.
        var step: Int?
        var scrollUp = false
        switch direction {
        case .up: if column { step = -1 }; scrollUp = true
        case .down: if column { step = 1 }
        case .left: guard !column else { return }; step = layoutDirection == .rightToLeft ? 1 : -1
        case .right: guard !column else { return }; step = layoutDirection == .rightToLeft ? -1 : 1
        @unknown default: return
        }
        // The engine has just moved the focus (it ran before us): done.
        if step != nil, Date().timeIntervalSince(lastFocusChange) < 0.2 { return }
        let pressedAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            if lastFocusChange >= pressedAt { return }  // the engine moved it (after us)
            let order = focusOrder
            if let step, let current = focus, let i = order.firstIndex(of: current) {
                let j = i + step
                if order.indices.contains(j) { focus = order[j]; return }
                if !column { return }  // the ends of a row: nothing to scroll
            } else if step != nil && !column {
                return
            }
            withAnimation(.easeOut(duration: 0.15)) {
                noticeOffset = scrollUp ? max(0, noticeOffset - 66) : min(noticeMaxOffset, noticeOffset + 66)
            }
        }
    }
    #endif

    private var ink: Color { config.textColor.swiftUIColor }
    private var surface: Color { config.backgroundColor.swiftUIColor }
}

/// Focus-fill button style for the 10-foot UI. The corners follow
/// `behavior.button_shape`: pill (capsule), rounded (10) or square.
struct TVConsentButtonStyle: ButtonStyle {
    let config: BannerConfig
    /// A quiet text link that takes the filled pill only when focused.
    var link: Bool = false
    /// Light text on a dark surface (Customize) instead of the light card.
    var onDark: Bool = false
    var height: CGFloat = 52
    /// `nil`: 22 pt (21 for the link).
    var fontSize: CGFloat? = nil
    /// Fill the width offered (the stacked buttons of panel and drawer).
    var fullWidth: Bool = false
    /// The narrowest a (non-link) button gets: 180 on layer 1, 220 in Customize.
    var minWidth: CGFloat = 180
    func makeBody(configuration: Configuration) -> some View {
        TVConsentButtonLabel(config: config, link: link, onDark: onDark, height: height,
                             fontSize: fontSize, fullWidth: fullWidth, minWidth: minWidth,
                             configuration: configuration)
    }
}

private struct TVConsentButtonLabel: View {
    let config: BannerConfig
    let link: Bool
    let onDark: Bool
    let height: CGFloat
    let fontSize: CGFloat?
    let fullWidth: Bool
    let minWidth: CGFloat
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused
    @Environment(\.cpPreviewFocused) private var previewFocused

    private var ink: Color { onDark ? config.textDarkColor.swiftUIColor : config.textColor.swiftUIColor }
    private var fill: Color { onDark ? config.textDarkColor.swiftUIColor : config.primaryColor.swiftUIColor }
    private var onFill: Color { onDark ? config.backgroundDarkColor.swiftUIColor : config.primaryTextColor.swiftUIColor }
    private var shape: AnyShape {
        if let r = config.buttonShape.radii.button { return AnyShape(RoundedRectangle(cornerRadius: r)) }
        return AnyShape(Capsule())
    }

    var body: some View {
        let focused = isFocused || previewFocused
        configuration.label
            .font(.system(size: fontSize ?? (link ? 21 : 22), weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, link ? 20 : 28)
            .frame(minWidth: link || fullWidth ? 0 : minWidth, maxWidth: fullWidth ? .infinity : nil, minHeight: height)
            .foregroundStyle(focused ? onFill : ink)
            .background(shape.fill(focused ? fill : Color.clear))
            .overlay(shape.stroke(focused || link ? Color.clear : ink.opacity(onDark ? 0.3 : 1), lineWidth: 2))
            .scaleEffect(focused ? 1.04 : 1)
            .animation(.easeOut(duration: 0.12), value: focused)
    }
}

private struct CPPreviewFocusedKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Snapshot renders only: draw the button as focused.
    var cpPreviewFocused: Bool {
        get { self[CPPreviewFocusedKey.self] }
        set { self[CPPreviewFocusedKey.self] = newValue }
    }
}

/// The panel's shape: the top corners rounded, the bottom ones square.
struct TopRoundedRectangle: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = max(0, min(radius, rect.width / 2, rect.height))
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.minX + r, y: rect.minY), radius: r)
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY + r), radius: r)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// The notice region of panel, drawer, bar and full: as tall as its content,
/// capped by the room offered and `maxHeight`; the rest is clipped and moved
/// into view by `offset` (Up/Down). A fade at the bottom says there is more.
struct NoticeScroll<Content: View>: View {
    let offset: CGFloat
    var maxHeight: CGFloat = .infinity
    @Binding var maxOffset: CGFloat
    @ViewBuilder let content: Content

    @State private var contentHeight: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0

    var body: some View {
        NoticeClipLayout(offset: offset, maxHeight: maxHeight) {
            content.background(GeometryReader { g in
                Color.clear.preference(key: NoticeContentHeightKey.self, value: g.size.height)
            })
        }
        .onPreferenceChange(NoticeContentHeightKey.self) { contentHeight = $0; update() }
        .background(GeometryReader { g in
            Color.clear.preference(key: NoticeViewportHeightKey.self, value: g.size.height)
        })
        .onPreferenceChange(NoticeViewportHeightKey.self) { viewportHeight = $0; update() }
        .clipped()
        .mask {
            VStack(spacing: 0) {
                Rectangle()
                if maxOffset - offset > 2 {
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 56)
                }
            }
        }
    }

    private func update() {
        maxOffset = max(0, contentHeight - viewportHeight)
    }
}

private struct NoticeContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct NoticeViewportHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// One child at its full height, moved up by `offset` (clamped); the layout's
/// own height is the child's, capped by the proposal and `maxHeight`.
struct NoticeClipLayout: Layout {
    var offset: CGFloat
    var maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let natural = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? natural.width,
                      height: min(natural.height, proposal.height ?? .infinity, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        let natural = child.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let shift = min(max(0, offset), max(0, natural.height - bounds.height))
        child.place(at: CGPoint(x: bounds.minX, y: bounds.minY - shift), anchor: .topLeading,
                    proposal: ProposedViewSize(width: bounds.width, height: natural.height))
    }
}
