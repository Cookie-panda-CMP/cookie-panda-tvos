import SwiftUI

/// TCF v2.2 "layer 2" for tvOS — a focusable, remote-navigable preferences
/// screen: the 11 IAB purposes (name + detail + illustrations inline), special
/// features (opt-in), and the vendor list. In consent-li mode every LI-eligible
/// purpose and LI-declaring vendor also gets an OBJECT toggle (opt-out).
///
/// The look matches the TV banner (layer 1) and every other TV SDK: the whole
/// screen in the banner background, the publisher's colors and
/// `behavior.button_shape`. A fixed header (title, Accept all / Save choices,
/// the key hint, a hairline) over one scrolling list: section captions, the
/// rows in tinted boxes, a switch on the right of each row. Sizes are points =
/// 1080p pixels. The tvOS focus engine moves the focus: Up/Down between the
/// buttons and rows (the list scrolls with it), Left/Right inside a button
/// row, OK switches a row or runs a button, Back (Menu) returns to layer 1.
///
/// Vendors are one row each (initials, name, a one-line summary, a "Legitimate
/// interest" tag, "Details ›", the switch). OK on the row switches the vendor;
/// Right moves to its "Details ›", which opens ``VendorDetailsView`` in place of
/// this screen. Back there returns here with that vendor's row focused.
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    /// GVL id→name maps for the per-vendor disclosure (#15/#19/#28).
    var names: GvlNames = GvlNames()
    /// consent-li mode: render the legitimate-interest OBJECT controls.
    let withLI: Bool
    /// Land on the vendors section on appear — how the layer-1
    /// "See our N vendors" button lands here (TCF v2.2 policy check #6).
    let openVendorList: Bool
    /// The edge, for the vendor details page's device storage list.
    let apiBaseUrl: URL?
    /// UI language: picks the vendor's privacy / legitimate-interest URLs.
    let locale: String
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>,
                 _ purposeLI: Set<Int>, _ vendorLI: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    // TCF v2.2 policy (validator check #21): nothing is pre-ticked for consent.
    // Legitimate interest is the inverse (opt-out): established until objected.
    @State private var purposeOn: Set<Int> = []
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int> = []
    @State private var purposeLIOn: Set<Int> = []
    @State private var vendorLIOn: Set<Int> = []
    @State private var liPrimed = false
    /// The first focus has been placed (or the viewer has moved it): stop
    /// pulling it to the vendors section.
    @State private var landed = false
    /// The vendor whose details page is open (it replaces this screen).
    @State private var detailVendor: GvlVendor?
    /// Back from a details page: focus this vendor's row once it is focusable.
    @State private var returnTo: Int?

    /// Every focusable control, so the screen can place the first focus and
    /// follow it (the last one scrolls the closing notes into view).
    enum Focus: Hashable {
        case acceptAll, save, liObject, liAllow
        case purpose(Int), purposeLI(Int), specialFeature(Int)
        case vendorsAll, vendorsNone, vendorLIObject, vendorLIAllow
        case vendor(Int), vendorDetails(Int), vendorLI(Int)
    }
    @FocusState private var focus: Focus?
    @Namespace private var focusScope

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        names: GvlNames = GvlNames(),
        withLI: Bool = false,
        openVendorList: Bool = false,
        apiBaseUrl: URL? = nil,
        locale: String = "en",
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.names = names
        self.withLI = withLI
        self.openVendorList = openVendorList
        self.apiBaseUrl = apiBaseUrl
        self.locale = locale
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
    }

    private var theme: CustomizeTheme { CustomizeTheme(config: config) }

    private var liPurposes: Set<Int> {
        guard withLI else { return [] }
        return Set(TCFCatalog.liEligiblePurposes.filter { id in
            vendors.contains { $0.legIntPurposes.contains(id) }
        })
    }
    private var liVendors: Set<Int> {
        guard withLI else { return [] }
        return Set(vendors.filter { !$0.legIntPurposes.filter(TCFCatalog.liEligiblePurposes.contains).isEmpty }.map(\.id))
    }

    @State private var previousFocus: Focus?

    private var lastFocusIsVendorRow: Bool {
        if case .vendor = lastFocus { return true }
        return false
    }
    private var lastVendorDetails: Focus? { vendors.last.map { .vendorDetails($0.id) } }

    /// The last focusable control: focusing it also scrolls "About your
    /// choices" (plain text, never focused) up into view.
    private var lastFocus: Focus {
        if let v = vendors.last { return liVendors.contains(v.id) ? .vendorLI(v.id) : .vendor(v.id) }
        if withLI { return .vendorLIAllow }
        return .vendorsNone
    }

    public var body: some View {
        let t = theme
        ZStack {
            preferences(t)
                // Kept alive under the details page, so the list keeps its
                // scroll position and the row can take the focus back.
                .opacity(detailVendor == nil ? 1 : 0)
                .disabled(detailVendor != nil)
                .accessibilityHidden(detailVendor != nil)
            if let v = detailVendor {
                VendorDetailsView(
                    vendor: v,
                    names: names,
                    theme: t,
                    showLIControl: withLI && liVendors.contains(v.id),
                    withLI: withLI,
                    locale: locale,
                    apiBaseUrl: apiBaseUrl,
                    consent: member($vendorOn, v.id),
                    legitimateInterest: member($vendorLIOn, v.id),
                    onBack: closeDetails
                )
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(t.bg.ignoresSafeArea())
        .ignoresSafeArea()
        .tint(t.primary)
        // On a details page Menu must not dismiss the whole cover (the system
        // does that before any `onExitCommand` runs): keep it, and go back to
        // the list instead.
        .interactiveDismissDisabled(detailVendor != nil)
        #if os(tvOS)
        // Back (Menu): from a details page to the vendor list; from here to
        // layer 1 without saving.
        .onExitCommand { if detailVendor != nil { closeDetails() } else { onClose() } }
        #endif
    }

    private func openDetails(_ v: GvlVendor) {
        returnTo = nil
        withAnimation(.easeOut(duration: 0.15)) { detailVendor = v }
    }

    private func closeDetails() {
        guard let id = detailVendor?.id else { return }
        returnTo = id
        withAnimation(.easeOut(duration: 0.15)) { detailVendor = nil }
        // The row is focusable again only once the list is re-enabled; retry
        // until the engine takes it (onChange clears `returnTo`).
        for delay in [0.05, 0.25, 0.5, 0.9] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard returnTo == id else { return }
                focus = .vendor(id)
            }
        }
    }

    private func preferences(_ t: CustomizeTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(t)
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    list(t)
                        .padding(.horizontal, CustomizeTheme.sidePadding)
                }
                .onChange(of: focus) { f in
                    if f != nil && f != .acceptAll { landed = true }
                    if let id = returnTo, f == .vendor(id) { returnTo = nil }
                    // Up/Down from a "Details ›" lands on the next row's
                    // "Details ›" (it sits right below): move it to the row.
                    if case .vendorDetails(let id)? = f, case .vendorDetails(let from)? = previousFocus, id != from {
                        previousFocus = f
                        focus = .vendor(id)
                        return
                    }
                    previousFocus = f
                    guard f == lastFocus || (lastFocusIsVendorRow && f == lastVendorDetails) else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(Anchor.end, anchor: .bottom) }
                }
                .onAppear {
                    if withLI && !liPrimed {  // LI opt-out: seed everything established
                        purposeLIOn = liPurposes
                        vendorLIOn = liVendors
                        liPrimed = true
                    }
                    // First focus is Accept all (top left, where the engine starts).
                    // From the vendor link: the vendors section. The focus engine
                    // only takes it once the full-screen cover has finished
                    // presenting, so try again until it sticks.
                    guard openVendorList else { return }
                    for delay in [0.1, 0.4, 0.8, 1.3] {
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            guard !landed else { return }
                            proxy.scrollTo(Anchor.vendors, anchor: .top)
                            focus = .vendorsAll
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Opaque backdrop: the sheet inherits a clear background when the SDK
        // is hosted in a transparent overlay window (UIKit apps), which let
        // the layer-1 banner bleed through the preferences screen.
        .background(t.bg.ignoresSafeArea())
        // The 160 / 56 margins are measured from the screen edge, not the
        // tvOS overscan safe area.
        .ignoresSafeArea()
        #if os(tvOS)
        .focusScope(focusScope)
        #endif
    }

    private enum Anchor: Hashable { case vendors, end }

    // MARK: - header (fixed)

    private func header(_ t: CustomizeTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Privacy preferences")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(t.fg)
            HStack(spacing: 16) {
                button("Accept all", .acceptAll, action: onAcceptAll)
                    #if os(tvOS)
                    .prefersDefaultFocus(!openVendorList, in: focusScope)
                    #endif
                button("Save choices", .save) { onSave(purposeOn, sfOn, vendorOn, purposeLIOn, vendorLIOn) }
                Spacer(minLength: 24)
                keyHintText(t)
                    .font(.system(size: 18))
                    .foregroundStyle(t.muted)
                    .lineLimit(1)
            }
            .padding(.top, 24)
            Rectangle().fill(t.line).frame(height: 2).padding(.top, 24)
        }
        .padding(.horizontal, CustomizeTheme.sidePadding)
        .padding(.top, 56)
    }

    /// The remote's keys, at the end of the header row.
    static let keyHint = "↑ ↓ Move · OK Switch · Back Return"
    /// The same while a vendor row (or its "Details ›") has the focus.
    static let vendorKeyHint = "↑ ↓ Move · OK Switch · → Details · Back Return"

    private var vendorRowFocused: Bool {
        switch focus {
        case .vendor?, .vendorDetails?, .vendorLI?: return true
        default: return false
        }
    }

    private func keyHintText(_ t: CustomizeTheme) -> Text {
        guard vendorRowFocused else { return Text(Self.keyHint) }
        return Text("↑ ↓ Move · OK Switch · ")
            + Text("→ Details").fontWeight(.semibold).foregroundColor(t.fg)
            + Text(" · Back Return")
    }

    // MARK: - list (scrolls)

    private func list(_ t: CustomizeTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if withLI {
                HStack(spacing: 16) {
                    button("Object to all legitimate interest", .liObject) { purposeLIOn = []; vendorLIOn = [] }
                    button("Allow all legitimate interest", .liAllow) { purposeLIOn = liPurposes; vendorLIOn = liVendors }
                }
                .padding(.top, 24)
                note(Self.legitimateInterestNote, t).padding(.top, 16)
            }

            caption("Purposes", t)
            box(t) {
                ForEach(Array(TCFCatalog.purposes.enumerated()), id: \.element.id) { i, p in
                    if i > 0 { hairline(t) }
                    purposeRows(p, set: $purposeOn, focusID: .purpose(p.id), counts: vendorCounts(for: p.id),
                                liEligible: liPurposes.contains(p.id), t: t)
                }
            }

            caption("Special features (off by default)", t)
            box(t) {
                ForEach(Array(TCFCatalog.specialFeatures.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { hairline(t) }
                    purposeRows(f, set: $sfOn, focusID: .specialFeature(f.id), liEligible: false,
                                isSpecialFeature: true, t: t)
                }
            }

            caption("Vendors (\(vendors.count))", t).id(Anchor.vendors)
            HStack(spacing: 16) {
                button("Allow all vendors", .vendorsAll) { vendorOn = Set(vendors.map(\.id)) }
                    #if os(tvOS)
                    .prefersDefaultFocus(openVendorList, in: focusScope)
                    #endif
                button("Allow no vendors", .vendorsNone) { vendorOn = [] }
            }
            if withLI {
                // Vendor-only legitimate interest (the purposes keep theirs).
                HStack(spacing: 16) {
                    button("Object to all legitimate interest", .vendorLIObject) { vendorLIOn = [] }
                    button("Allow all legitimate interest", .vendorLIAllow) { vendorLIOn = liVendors }
                }
                .padding(.top, 16)
            }
            if !vendors.isEmpty {
                box(t) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(vendors.enumerated()), id: \.element.id) { i, v in
                            if i > 0 { hairline(t) }
                            vendorRows(v, t: t)
                        }
                    }
                }
                .padding(.top, 24)
            }

            caption("About your choices", t)
            VStack(alignment: .leading, spacing: 12) {
                if !withLI {
                    // Consent-only: no LI claimed, stated explicitly (#18/#22/#23/#26).
                    note(Self.consentOnlyStatement, t)
                }
                // TCF v2.2: disclose the CMP's own signal storage, named (#30).
                note(Self.storageDisclosure, t)
            }
            // Room to scroll the last item up to a readable spot (40% of 1080);
            // its top 48 is where the last row scrolls the notes to.
            Color.clear.frame(height: 48).id(Anchor.end)
            Color.clear.frame(height: 432 - 48)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - pieces

    private func button(_ label: String, _ id: Focus, action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .buttonStyle(TVConsentButtonStyle(config: config, minWidth: 220))
            .focused($focus, equals: id)
    }

    private func caption(_ text: String, _ t: CustomizeTheme) -> some View {
        Text(text.uppercased())
            .font(.system(size: 16, weight: .bold))
            .tracking(16 * 0.08)
            .foregroundStyle(t.muted)
            .padding(.top, 32)
            .padding(.bottom, 10)
    }

    private func note(_ text: String, _ t: CustomizeTheme) -> some View {
        Text(text)
            .font(.system(size: 18))
            .lineSpacing(CustomizeTheme.noteLineSpacing)
            .foregroundStyle(t.muted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func hairline(_ t: CustomizeTheme) -> some View {
        Rectangle().fill(t.line).frame(height: 2)
    }

    private func box<Content: View>(_ t: CustomizeTheme, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: t.boxRadius).fill(t.tint))
    }

    @ViewBuilder
    private func purposeRows(_ p: ConsentPurpose, set: Binding<Set<Int>>, focusID: Focus, counts: String = "",
                             liEligible: Bool, isSpecialFeature: Bool = false, t: CustomizeTheme) -> some View {
        // Policy Appendix B(b) / check #15 wants the STANDARD text. The GVL is the
        // only authoritative copy, so prefer what we fetched and treat the bundled
        // catalog as the offline fallback — bundling alone is how Special Feature 2's
        // name went stale when GVL v172 renamed it.
        let liveName = (isSpecialFeature ? names.specialFeatures[p.id] : names.purposes[p.id]) ?? p.name
        let liveDetail = (isSpecialFeature ? names.specialFeatureDescriptions[p.id] : names.purposeDescriptions[p.id]) ?? p.detail
        let liveIllustrations = (isSpecialFeature ? names.specialFeatureIllustrations[p.id] : names.purposeIllustrations[p.id]) ?? p.illustrations
        toggleRow(isOn: member(set, p.id), focusID: focusID, t: t) {
            Text(liveName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(t.fg)
            // Per-purpose legal-basis counts (TCF v2.2 check #25).
            if !counts.isEmpty {
                Text(counts).font(.system(size: 17)).foregroundStyle(t.muted).padding(.top, 4)
            }
            Text(liveDetail)
                .font(.system(size: 18))
                .lineSpacing(CustomizeTheme.noteLineSpacing)
                .foregroundStyle(t.muted)
                .padding(.top, 8)
            // TCF v2.2 policy check #15 — standard illustrations.
            ForEach(Array(liveIllustrations.enumerated()), id: \.offset) { _, ex in
                Text("Example: " + ex)
                    .font(.system(size: 18))
                    .lineSpacing(CustomizeTheme.noteLineSpacing)
                    .foregroundStyle(t.muted)
                    .padding(.top, 8)
            }
        }
        if liEligible {
            hairline(t)
            // The legitimate-interest OBJECT control (opt-out, on until objected).
            liRow(isOn: member($purposeLIOn, p.id), focusID: .purposeLI(p.id), t: t)
        }
    }

    @ViewBuilder
    private func vendorRows(_ v: GvlVendor, t: CustomizeTheme) -> some View {
        let isOn = member($vendorOn, v.id)
        let rowFocused = focus == .vendor(v.id) || focus == .vendorDetails(v.id)
        let rowShape = RoundedRectangle(cornerRadius: t.rowRadius)
        HStack(spacing: 0) {
            // The row itself: OK switches the vendor.
            Button { isOn.wrappedValue.toggle() } label: {
                HStack(spacing: 0) {
                    VendorBadge(name: v.name, size: 52, fontSize: 19, theme: t)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(v.name)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(t.fg)
                            .lineLimit(1)
                        // Purposes, legitimate interest, cookies, retention; the
                        // full disclosure is on the details page.
                        Text(VendorFormat.summary(v))
                            .font(.system(size: 17))
                            .foregroundStyle(t.muted)
                            .lineLimit(2)
                    }
                    .padding(.leading, 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !v.legIntPurposes.isEmpty {
                        Text("Legitimate interest")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(t.muted)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .overlay(t.chipShape.stroke(t.line2, lineWidth: 1.5))
                            .padding(.leading, 16)
                    }
                }
                .padding(.leading, 24)
                .padding(.vertical, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(VendorRowButtonStyle())
            .focused($focus, equals: .vendor(v.id))
            .accessibilityValue(isOn.wrappedValue ? "On" : "Off")

            // Right from the row: opens the details page.
            Button { openDetails(v) } label: {
                HStack(spacing: 10) {
                    Text("Details")
                    Image(systemName: "chevron.forward").font(.system(size: 17, weight: .bold))
                }
            }
            .buttonStyle(VendorDetailsButtonStyle(theme: t))
            .focused($focus, equals: .vendorDetails(v.id))
            .accessibilityLabel(Text("Details, \(v.name)"))
            .padding(.leading, 20)

            CustomizeSwitch(isOn: isOn.wrappedValue, theme: t)
                .padding(.leading, 22)
                .padding(.trailing, 24)
        }
        .background(rowShape.fill(rowFocused ? t.focusBg : Color.clear))
        .overlay(rowShape.strokeBorder(t.primary, lineWidth: 3).opacity(rowFocused ? 1 : 0))
        if withLI && liVendors.contains(v.id) {
            hairline(t)
            liRow(isOn: member($vendorLIOn, v.id), focusID: .vendorLI(v.id), t: t)
        }
    }

    private func liRow(isOn: Binding<Bool>, focusID: Focus, t: CustomizeTheme) -> some View {
        toggleRow(isOn: isOn, focusID: focusID, indent: 48, t: t) {
            Text("Legitimate interest — on unless you object")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(t.fg)
        }
    }

    /// One row: the text column on the left, the switch on the right. The
    /// whole row is the focusable control; OK flips the switch.
    private func toggleRow<Label: View>(isOn: Binding<Bool>, focusID: Focus, indent: CGFloat = 0, t: CustomizeTheme,
                                        @ViewBuilder label: () -> Label) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 0) { label() }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CustomizeSwitch(isOn: isOn.wrappedValue, theme: t)
            }
            .padding(.leading, indent)
        }
        .buttonStyle(CustomizeRowStyle(theme: t))
        .focused($focus, equals: focusID)
        .accessibilityValue(isOn.wrappedValue ? "On" : "Off")
    }

    /// consent-li transparency note (validator checks #18/#22/#23/#26).
    static let legitimateInterestNote =
        "Some vendors process a limited set of your data under legitimate "
        + "interest instead of asking for consent — permitted only for "
        + "measurement, audience insight and service-improvement purposes. It is "
        + "active by default; use the legitimate-interest toggles to object."

    /// Shown only in consent-only mode (no LI claimed at all).
    public static let consentOnlyStatement =
        "No processing here relies on legitimate interest. Every purpose and "
        + "vendor above is requested on the basis of your consent alone, so "
        + "nothing happens unless you switch it on and there is no "
        + "legitimate-interest processing for you to object to."

    /// TCF v2.2 policy check #25 — legal-basis counts per purpose.
    private func vendorCounts(for purposeId: Int) -> String {
        guard !vendors.isEmpty else { return "" }
        let consent = vendors.filter { $0.purposes.contains(purposeId) }.count
        let li = vendors.filter { $0.legIntPurposes.contains(purposeId) }.count
        var out = "\(consent) vendor\(consent == 1 ? "" : "s") seek consent"
        if li > 0 { out += ", \(li) rely on legitimate interest" }
        return out
    }

    /// TCF v2.2 policy check #30 — the CMP must disclose its own storage, named.
    static let storageDisclosure =
        "Cookie Panda stores your consent in this app's storage under the "
        + "standard IAB TCF keys (IABTCF_TCString, IABTCF_gdprApplies and the "
        + "other IABTCF_* entries) for up to 12 months, so your decision is "
        + "remembered on this device."

    private func member(_ set: Binding<Set<Int>>, _ id: Int) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(id) },
            set: { on in if on { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) } }
        )
    }
}

// MARK: - look

/// Layer 2's colors and corners, resolved from the same values as layer 1:
/// the banner background / text / primary colors and `behavior.button_shape`.
struct CustomizeTheme {
    let bg: Color
    let fg: Color
    let primary: Color
    let primaryText: Color
    let shape: ButtonShape

    init(config: BannerConfig) {
        bg = config.backgroundColor.swiftUIColor
        fg = config.textColor.swiftUIColor
        primary = config.primaryColor.swiftUIColor
        primaryText = config.primaryTextColor.swiftUIColor
        shape = config.buttonShape
    }

    var muted: Color { fg.opacity(0.72) }
    var line: Color { fg.opacity(0.16) }
    /// A stronger outline (the "Legitimate interest" tag).
    var line2: Color { fg.opacity(0.24) }
    var tint: Color { fg.opacity(0.06) }
    var focusBg: Color { primary.opacity(0.14) }

    /// The section boxes (the layer-1 purposes box radius: 16 / 12 / 2).
    var boxRadius: CGFloat { shape.radii.purposesBox }
    /// A focused row (12 / 10 / 0).
    var rowRadius: CGFloat { shape.radii.row }
    /// The switch track, 34 high: round / 10 / 0.
    var switchRadius: CGFloat {
        switch shape {
        case .pill: return 17
        case .rounded: return 10
        case .square: return 0
        }
    }

    /// The vendor initials badge: a circle for pill, 12 rounded, 2 square.
    func badgeRadius(_ size: CGFloat) -> CGFloat {
        switch shape {
        case .pill: return size / 2
        case .rounded: return 12
        case .square: return 2
        }
    }
    /// Chips and tags: capsule / 8 / 0.
    var chipShape: AnyShape {
        switch shape {
        case .pill: return AnyShape(Capsule())
        case .rounded: return AnyShape(RoundedRectangle(cornerRadius: 8))
        case .square: return AnyShape(Rectangle())
        }
    }
    /// The buttons' shape (capsule / 10 / 0), for the "Details ›" pill.
    var buttonShape: AnyShape {
        if let r = shape.radii.button { return AnyShape(RoundedRectangle(cornerRadius: r)) }
        return AnyShape(Capsule())
    }
    /// The QR code's white square (10 / 8 / 0), as on the banner.
    var qrRadius: CGFloat { shape.radii.qr }

    static let sidePadding: CGFloat = 160
    /// 18 pt text at a 1.5 line height.
    static let noteLineSpacing: CGFloat = 5.5
}

/// A list row: no lift, no platter. Focused = a `primary`-tinted fill with a
/// 3 pt `primary` ring inside the row edge.
struct CustomizeRowStyle: ButtonStyle {
    let theme: CustomizeTheme
    var horizontalPadding: CGFloat = 24
    var verticalPadding: CGFloat = 18
    func makeBody(configuration: Configuration) -> some View {
        CustomizeRowBody(theme: theme, horizontalPadding: horizontalPadding, verticalPadding: verticalPadding,
                         configuration: configuration)
    }
}

private struct CustomizeRowBody: View {
    let theme: CustomizeTheme
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused
    @Environment(\.cpPreviewFocused) private var previewFocused

    var body: some View {
        let focused = isFocused || previewFocused
        let shape = RoundedRectangle(cornerRadius: theme.rowRadius)
        configuration.label
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(focused ? theme.focusBg : Color.clear))
            .overlay(shape.strokeBorder(theme.primary, lineWidth: 3).opacity(focused ? 1 : 0))
            .contentShape(Rectangle())
    }
}

/// The vendor row's own button: no look of its own (the row draws the focus).
struct VendorRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// "Details ›" on a vendor row: 44 high, 19 semibold, the button corners;
/// focused = primary fill with primary-text label.
struct VendorDetailsButtonStyle: ButtonStyle {
    let theme: CustomizeTheme
    func makeBody(configuration: Configuration) -> some View {
        VendorDetailsButtonBody(theme: theme, configuration: configuration)
    }
}

private struct VendorDetailsButtonBody: View {
    let theme: CustomizeTheme
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused
    @Environment(\.cpPreviewFocused) private var previewFocused

    var body: some View {
        let focused = isFocused || previewFocused
        configuration.label
            .font(.system(size: 19, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(focused ? theme.primaryText : theme.fg)
            .padding(.horizontal, 20)
            .frame(height: 44)
            .background(theme.buttonShape.fill(focused ? theme.primary : Color.clear))
            .animation(.easeOut(duration: 0.12), value: focused)
    }
}

/// The on/off switch at the end of a row: 64×34, a 26 knob inset 4.
struct CustomizeSwitch: View {
    let isOn: Bool
    let theme: CustomizeTheme

    var body: some View {
        let r = theme.switchRadius
        ZStack(alignment: isOn ? .trailing : .leading) {
            RoundedRectangle(cornerRadius: r)
                .fill(isOn ? theme.primary : theme.line)
                .frame(width: 64, height: 34)
            RoundedRectangle(cornerRadius: max(0, r - 4))
                .fill(isOn ? theme.primaryText : theme.fg)
                .frame(width: 26, height: 26)
                .padding(4)
        }
        .frame(width: 64, height: 34)
        .animation(.easeOut(duration: 0.12), value: isOn)
        .accessibilityHidden(true)
    }
}
