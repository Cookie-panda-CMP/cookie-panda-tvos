import SwiftUI

/// One vendor's full TCF disclosure on the TV, opened from the vendor list in
/// Customize ("Details ›"). It replaces the Customize screen; Back (Menu, or
/// "Back to all vendors") returns to the list with that vendor's row focused.
///
/// A fixed header (breadcrumb, initials badge, name, the IAB id and counts, and
/// a box with the consent switch, the legitimate-interest switch in consent-li
/// mode, and "Back to all vendors") over a scrolling body that has nothing to
/// focus: Down from the last header row scrolls it by 40% of the screen, Up
/// scrolls it back and, at the top, returns to the header rows.
///
/// Every disclosure the old one-line text block had is here: consent and
/// legitimate-interest purposes (with their real IAB ids), special purposes,
/// features, special features, cookie max age + refresh, non-cookie access,
/// standard and per-purpose retention, data categories, the privacy policy and
/// legitimate-interest claim URLs (as QR codes) and the device storage list.
/// Colors and corners are the Customize screen's (``CustomizeTheme``).
struct VendorDetailsView: View {
    let vendor: GvlVendor
    let names: GvlNames
    let theme: CustomizeTheme
    /// consent-li mode and the vendor declares legitimate interest: show the
    /// "Legitimate interest" switch.
    let showLIControl: Bool
    let withLI: Bool
    let locale: String
    let apiBaseUrl: URL?
    @Binding var consent: Bool
    @Binding var legitimateInterest: Bool
    let onBack: () -> Void

    enum Field: Hashable { case consent, li, back }
    @FocusState private var focus: Field?
    @Namespace private var scope

    @State private var offset: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0
    @State private var lastFocusChange = Date.distantPast
    @State private var storage: VendorStorageState = .loading
    @State private var placed = false
    @Environment(\.layoutDirection) private var layoutDirection

    private var maxOffset: CGFloat { max(0, contentHeight - viewportHeight) }
    /// One press scrolls 40% of the 1080 screen.
    static let scrollStep: CGFloat = 432
    static let maxTableRows = 40

    var body: some View {
        let t = theme
        VStack(alignment: .leading, spacing: 0) {
            header(t)
            scrollBody(t)
        }
        .padding(.horizontal, CustomizeTheme.sidePadding)
        .padding(.top, 56)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(t.bg.ignoresSafeArea())
        .ignoresSafeArea()
        #if os(tvOS)
        .focusScope(scope)
        .onMoveCommand(perform: onMove)
        // Back (Menu) returns to the vendor list, not to layer 1.
        .onExitCommand(perform: onBack)
        #endif
        .onChange(of: focus) { _ in lastFocusChange = Date() }
        .onAppear {
            if let hit = VendorStorage.cached(vendor.id) { storage = hit }
            // First focus: "Allow {name}". The engine may not take it until the
            // list has handed focus over, so try again until it sticks.
            for delay in [0.05, 0.3, 0.7] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    guard !placed else { return }
                    focus = .consent
                    if focus == .consent { placed = true }
                }
            }
        }
        .task(id: vendor.id) {
            storage = await VendorStorage.load(vendor: vendor, apiBaseUrl: apiBaseUrl)
        }
    }

    // MARK: - header (fixed)

    private func header(_ t: CustomizeTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            (Text("Privacy preferences ")
                + Text(Image(systemName: "chevron.forward")).font(.system(size: 14, weight: .semibold))
                + Text(" ")
                + Text("Vendors").fontWeight(.semibold).foregroundColor(t.fg))
                .font(.system(size: 18))
                .foregroundStyle(t.muted)
                .padding(.bottom, 8)

            HStack(alignment: .top, spacing: 40) {
                HStack(spacing: 28) {
                    VendorBadge(name: vendor.name, size: 76, fontSize: 27, theme: t)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(vendor.name)
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(t.fg)
                            .lineLimit(2)
                        Text(VendorFormat.subline(vendor))
                            .font(.system(size: 19))
                            .foregroundStyle(t.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                controls(t).frame(width: 560)
            }

            Rectangle().fill(t.line).frame(height: 2).padding(.top, 22)
        }
    }

    private func controls(_ t: CustomizeTheme) -> some View {
        // While the body is scrolled the switches can't take focus, so Up from
        // "Back to all vendors" scrolls the body back first.
        let scrolled = offset > 0
        return VStack(spacing: 0) {
            switchRow("Allow \(vendor.name)", VendorFormat.consentLine(vendor), isOn: $consent, field: .consent, t)
                .disabled(scrolled)
                #if os(tvOS)
                .prefersDefaultFocus(true, in: scope)
                #endif
            if showLIControl {
                hairline(t)
                switchRow("Legitimate interest", "On unless you object", isOn: $legitimateInterest, field: .li, t)
                    .disabled(scrolled)
            }
            hairline(t)
            Button(action: onBack) {
                HStack(spacing: 10) {
                    Image(systemName: "chevron.backward").font(.system(size: 17, weight: .semibold))
                    Text("Back to all vendors").font(.system(size: 19, weight: .semibold))
                }
                .foregroundStyle(t.fg)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(CustomizeRowStyle(theme: t, horizontalPadding: 22, verticalPadding: 12))
            .focused($focus, equals: .back)
        }
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: t.boxRadius).fill(t.tint))
    }

    private func switchRow(_ title: String, _ sub: String, isOn: Binding<Bool>, field: Field,
                           _ t: CustomizeTheme) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 21, weight: .semibold)).foregroundStyle(t.fg).lineLimit(1)
                    Text(sub).font(.system(size: 16)).foregroundStyle(t.muted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CustomizeSwitch(isOn: isOn.wrappedValue, theme: t)
            }
        }
        .buttonStyle(CustomizeRowStyle(theme: t, horizontalPadding: 22, verticalPadding: 14))
        .focused($focus, equals: field)
        .accessibilityValue(isOn.wrappedValue ? "On" : "Off")
    }

    private func hairline(_ t: CustomizeTheme) -> some View {
        Rectangle().fill(t.line).frame(height: 2)
    }

    // MARK: - body (scrolls, nothing focusable)

    private func scrollBody(_ t: CustomizeTheme) -> some View {
        NoticeClipLayout(offset: offset, maxHeight: .infinity) {
            content(t).background(GeometryReader { g in
                Color.clear.preference(key: DetailsContentHeightKey.self, value: g.size.height)
            })
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GeometryReader { g in
            Color.clear.preference(key: DetailsViewportHeightKey.self, value: g.size.height)
        })
        .clipped()
        .onPreferenceChange(DetailsContentHeightKey.self) { contentHeight = $0 }
        .onPreferenceChange(DetailsViewportHeightKey.self) { viewportHeight = $0 }
        .overlay(alignment: .topTrailing) { scrollbar(t) }
    }

    /// 4 wide, 40 to the right of the content (x = 1920 − 120).
    @ViewBuilder private func scrollbar(_ t: CustomizeTheme) -> some View {
        if maxOffset > 1 {
            let track = max(0, viewportHeight - 26 - 40)
            let thumb = max(48, track * viewportHeight / max(1, contentHeight))
            let y = (track - thumb) * min(1, offset / maxOffset)
            ZStack(alignment: .top) {
                Capsule().fill(t.line).frame(width: 4, height: track)
                Capsule().fill(t.muted).frame(width: 4, height: thumb).offset(y: y)
            }
            .frame(width: 4, height: track, alignment: .top)
            .padding(.top, 26)
            .offset(x: layoutDirection == .rightToLeft ? -40 : 40)
            .animation(.easeOut(duration: 0.2), value: offset)
        }
    }

    private func content(_ t: CustomizeTheme) -> some View {
        // 1600 wide: 1.3 fr | 32 | 1 fr.
        let gap: CGFloat = 32
        let left = ((1920 - 2 * CustomizeTheme.sidePadding - gap) * 1.3 / 2.3).rounded()
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: gap) {
                VStack(alignment: .leading, spacing: 20) { leftCards(t) }
                    .frame(width: left, alignment: .topLeading)
                VStack(alignment: .leading, spacing: 20) { rightCards(t) }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            storageCard(t)
        }
        .padding(.top, 26)
        .padding(.bottom, 64)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - left column: what it does

    private func purposeName(_ id: Int) -> String {
        names.purposes[id] ?? TCFCatalog.purposes.first { $0.id == id }?.name ?? "Purpose \(id)"
    }
    private func specialPurposeName(_ id: Int) -> String { names.specialPurposes[id] ?? "Special purpose \(id)" }
    private func featureName(_ id: Int) -> String { names.features[id] ?? "Feature \(id)" }
    private func specialFeatureName(_ id: Int) -> String {
        names.specialFeatures[id] ?? TCFCatalog.specialFeatures.first { $0.id == id }?.name ?? "Special feature \(id)"
    }

    @ViewBuilder private func leftCards(_ t: CustomizeTheme) -> some View {
        if !vendor.purposes.isEmpty {
            card("Asks your consent for", count: vendor.purposes.count, t: t) {
                items(vendor.purposes.map { (.number($0), purposeName($0)) }, t)
            }
        }
        if !vendor.legIntPurposes.isEmpty {
            card("Legitimate interest", count: vendor.legIntPurposes.count,
                 note: withLI ? "You can object" : nil, t: t) {
                items(vendor.legIntPurposes.map { (.outlined($0), purposeName($0)) }, t)
            }
        }
        if !vendor.specialPurposes.isEmpty {
            card("Always on", count: vendor.specialPurposes.count,
                 note: "Special purposes · you can't switch these off", t: t) {
                items(vendor.specialPurposes.map { (.check, specialPurposeName($0)) }, t)
            }
        }
        if !vendor.features.isEmpty {
            card("Features it uses", count: vendor.features.count, t: t) {
                items(vendor.features.map { (.check, featureName($0)) }, t)
            }
        }
        if !vendor.specialFeatures.isEmpty {
            card("Special features", count: vendor.specialFeatures.count,
                 note: "Only with your opt-in above", t: t) {
                items(vendor.specialFeatures.map { (.check, specialFeatureName($0)) }, t)
            }
        }
    }

    private enum Mark { case number(Int), outlined(Int), check }

    private func items(_ list: [(Mark, String)], _ t: CustomizeTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 14) {
                    mark(item.0, t).padding(.top, 1)
                    Text(item.1)
                        .font(.system(size: 19))
                        .lineSpacing(7)
                        .foregroundStyle(t.fg)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 7)
            }
        }
    }

    @ViewBuilder private func mark(_ m: Mark, _ t: CustomizeTheme) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        switch m {
        case .number(let id):
            Text("\(id)").font(.system(size: 13, weight: .bold)).foregroundStyle(t.primaryText)
                .frame(width: 24, height: 24).background(shape.fill(t.primary))
        case .outlined(let id):
            Text("\(id)").font(.system(size: 13, weight: .bold)).foregroundStyle(t.fg)
                .frame(width: 24, height: 24).overlay(shape.strokeBorder(t.primary, lineWidth: 2))
        case .check:
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(t.fg)
                .frame(width: 24, height: 24).background(shape.fill(t.line))
        }
    }

    // MARK: - right column: storage, data, links

    @ViewBuilder private func rightCards(_ t: CustomizeTheme) -> some View {
        storageStats(t)
        if !vendor.dataDeclaration.isEmpty {
            card("Data it collects", count: vendor.dataDeclaration.count, t: t) {
                VendorFlowLayout(spacing: 8) {
                    ForEach(vendor.dataDeclaration, id: \.self) { id in
                        chip(names.dataCategories[id] ?? "Data category \(id)", t)
                    }
                }
            }
        }
        if let p = vendor.privacyUrl(locale: locale), !p.isEmpty {
            qrCard("Privacy policy", url: p, t)
        }
        if let li = vendor.legIntUrl(locale: locale), !li.isEmpty {
            qrCard("Legitimate interest claim", url: li, t)
        }
    }

    private func storageStats(_ t: CustomizeTheme) -> some View {
        // Cookie lifetime.
        let cookie: (big: String, unit: String?, label: String)
        if !vendor.usesCookies {
            cookie = ("No cookies", nil, "Cookie lifetime")
        } else if let s = vendor.cookieMaxAgeSeconds, s > 0 {
            let d = VendorFormat.days(fromSeconds: s)
            let parts = VendorFormat.duration(days: d).split(separator: " ", maxSplits: 1).map(String.init)
            cookie = (parts[0], parts.count > 1 ? parts[1] : nil, "Cookies last up to \(VendorFormat.count(d, "day", "days"))")
        } else {
            cookie = ("Session", nil, "Session cookies only")
        }
        let keeps: (big: String, unit: String?)
        if let r = vendor.stdRetention, r > 0 {
            keeps = ("\(r)", r == 1 ? "day" : "days")
        } else {
            keeps = ("Not stated", nil)
        }
        return card("Storage on this TV", t: t) {
            HStack(alignment: .top, spacing: 0) {
                stat(cookie.big, cookie.unit, cookie.label, t)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Rectangle().fill(t.line).frame(width: 2)
                stat(keeps.big, keeps.unit, "Keeps your data", t)
                    .padding(.leading, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 0) {
                fact("Uses cookies", vendor.usesCookies ? "Yes" : "No", t)
                fact("Refreshes cookies", vendor.cookieRefresh ? "Yes" : "No", t)
                fact("Other storage (not cookies)", vendor.usesNonCookieAccess ? "Yes" : "No", t)
                ForEach(vendor.purposeRetention.sorted { $0.key < $1.key }, id: \.key) { e in
                    fact("Kept for \(purposeName(e.key))", VendorFormat.count(e.value, "day", "days"), t)
                }
                ForEach(vendor.specialPurposeRetention.sorted { $0.key < $1.key }, id: \.key) { e in
                    fact("Kept for \(specialPurposeName(e.key))", VendorFormat.count(e.value, "day", "days"), t)
                }
            }
            .padding(.top, 12)
            .overlay(alignment: .top) { hairline(t) }
            .padding(.top, 16)
        }
    }

    private func stat(_ big: String, _ unit: String?, _ label: String, _ t: CustomizeTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(big).font(.system(size: 40, weight: .bold)).foregroundStyle(t.fg)
                if let unit { Text(unit).font(.system(size: 20, weight: .semibold)).foregroundStyle(t.muted) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Text(label).font(.system(size: 16)).foregroundStyle(t.muted)
        }
    }

    private func fact(_ label: String, _ value: String, _ t: CustomizeTheme) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(label).foregroundStyle(t.muted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value).foregroundStyle(t.fg).fixedSize()
        }
        .font(.system(size: 18))
        .padding(.vertical, 5)
    }

    private func chip(_ text: String, _ t: CustomizeTheme) -> some View {
        Text(text)
            .font(.system(size: 16))
            .foregroundStyle(t.fg)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(t.chipShape.fill(t.bg))
            .overlay(t.chipShape.stroke(t.line, lineWidth: 1.5))
    }

    private func qrCard(_ title: String, url: String, _ t: CustomizeTheme) -> some View {
        HStack(spacing: 22) {
            qr(url, t)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 20, weight: .bold)).foregroundStyle(t.fg)
                Text("Scan with your phone to read it, or go to\n" + VendorFormat.hostPath(url))
                    .font(.system(size: 16))
                    .lineSpacing(7)
                    .foregroundStyle(t.muted)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: t.boxRadius).fill(t.tint))
    }

    /// A white 132 square, 10 inside, corners per `button_shape` (the banner's QR).
    private func qr(_ url: String, _ t: CustomizeTheme) -> some View {
        VendorQRCode(text: url)
            .frame(width: 112, height: 112)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: t.qrRadius).fill(Color.white))
            .accessibilityLabel(Text(VendorFormat.hostPath(url)))
    }

    // MARK: - full width: the device storage list

    private func storageCard(_ t: CustomizeTheme) -> some View {
        var count: Int?
        if case .loaded(let items) = storage { count = items.count }
        return card("What it stores on your device", count: count,
                    note: count == nil ? nil : "From \(vendor.name)'s device storage disclosure", t: t) {
            switch storage {
            case .loading:
                stateText("Loading what it stores…", t)
            case .empty:
                stateText("No storage items declared.", t)
            case .failed:
                if let url = vendor.deviceStorageDisclosureUrl, !url.isEmpty {
                    HStack(spacing: 22) {
                        qr(url, t)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Couldn't load the storage list.")
                                .font(.system(size: 20, weight: .bold)).foregroundStyle(t.fg)
                            Text("Scan with your phone to read it, or go to\n" + VendorFormat.hostPath(url))
                                .font(.system(size: 16)).lineSpacing(7).foregroundStyle(t.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 4)
                } else {
                    stateText("Couldn't load the storage list.", t)
                }
            case .loaded(let items):
                table(items, t)
            }
        }
    }

    private func stateText(_ s: String, _ t: CustomizeTheme) -> some View {
        Text(s).font(.system(size: 18)).foregroundStyle(t.muted).padding(.vertical, 4)
    }

    private static let columns: [CGFloat] = [300, 260, 220, 230]

    private func table(_ items: [VendorStorageItem], _ t: CustomizeTheme) -> some View {
        let c = Self.columns
        let shown = Array(items.prefix(Self.maxTableRows))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                th("Name", t).frame(width: c[0], alignment: .leading)
                th("Type", t).frame(width: c[1], alignment: .leading)
                th("Expires", t).frame(width: c[2], alignment: .leading)
                th("Domain", t).frame(width: c[3], alignment: .leading)
                th("Used for", t).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.bottom, 10)
            ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 0) {
                    Text(item.identifier)
                        .font(.system(size: 16, design: .monospaced))
                        .foregroundStyle(t.fg)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 6).fill(t.bg))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(t.line, lineWidth: 1.5))
                        .padding(.trailing, 12)
                        .frame(width: c[0], alignment: .leading)
                    td(VendorFormat.storageType(item.type), t.fg).frame(width: c[1], alignment: .leading)
                    td(VendorFormat.expires(item.maxAgeSeconds), t.fg).frame(width: c[2], alignment: .leading)
                    td(item.domains.isEmpty ? "—" : item.domains.joined(separator: ", "), t.muted)
                        .frame(width: c[3], alignment: .leading)
                    td(VendorFormat.usedFor(item), t.muted).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 11)
                .overlay(alignment: .top) { hairline(t) }
            }
            if items.count > shown.count, let url = vendor.deviceStorageDisclosureUrl {
                HStack(spacing: 22) {
                    qr(url, t)
                    Text("+ \(items.count - shown.count) more — scan the QR code for the full list")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(t.fg)
                }
                .padding(.top, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { hairline(t) }
            }
        }
    }

    private func th(_ s: String, _ t: CustomizeTheme) -> some View {
        Text(s.uppercased())
            .font(.system(size: 14, weight: .bold))
            .tracking(14 * 0.06)
            .foregroundStyle(t.muted)
            .padding(.trailing, 12)
    }

    private func td(_ s: String, _ color: Color) -> some View {
        Text(s)
            .font(.system(size: 17))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.trailing, 12)
            .padding(.top, 2)
    }

    // MARK: - card

    private func card<Content: View>(_ title: String, count: Int? = nil, note: String? = nil, t: CustomizeTheme,
                                     @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(title.uppercased())
                    .font(.system(size: 16, weight: .bold))
                    .tracking(16 * 0.08)
                    .foregroundStyle(t.muted)
                if let count {
                    Text("\(count)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(t.fg)
                        .padding(.horizontal, 9)
                        .frame(minWidth: 30, minHeight: 24)
                        .background(Capsule().fill(t.line))
                }
                Spacer(minLength: 16)
                if let note {
                    Text(note).font(.system(size: 15, weight: .medium)).foregroundStyle(t.muted).lineLimit(1)
                }
            }
            .padding(.bottom, 12)
            content()
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: t.boxRadius).fill(t.tint))
    }

    // MARK: - remote

    #if os(tvOS)
    /// Down with nowhere to move the focus (the last header row) scrolls the
    /// body; Up scrolls it back (the switches are disabled while it is
    /// scrolled, so the focus stays put until the top).
    private func onMove(_ direction: MoveCommandDirection) {
        guard direction == .up || direction == .down else { return }
        // The engine has just moved the focus (it ran before us): done.
        if Date().timeIntervalSince(lastFocusChange) < 0.2 { return }
        let pressedAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            if lastFocusChange >= pressedAt { return }  // the engine moved it (after us)
            withAnimation(.easeOut(duration: 0.2)) {
                offset = direction == .down ? min(maxOffset, offset + Self.scrollStep)
                                            : max(0, offset - Self.scrollStep)
            }
        }
    }
    #endif
}

/// The initials in a `line` square / circle: circle for pill, 12 rounded, 2 square.
struct VendorBadge: View {
    let name: String
    let size: CGFloat
    let fontSize: CGFloat
    let theme: CustomizeTheme

    var body: some View {
        Text(VendorFormat.initials(name))
            .font(.system(size: fontSize, weight: .bold))
            .foregroundStyle(theme.fg)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: theme.badgeRadius(size)).fill(theme.line))
            .accessibilityHidden(true)
    }
}

private struct DetailsContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct DetailsViewportHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
