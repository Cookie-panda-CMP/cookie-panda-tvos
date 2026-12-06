import Foundation
import SwiftUI

/// Cookie Panda tvOS SDK version (also the recommended SwiftPM release tag).
public enum CookiePandaSDK {
    public static let version = "0.4.10"
}

/// Public re-show entry point (TCF v2.2 policy checks #31/#32 — withdrawal must
/// be as easy as consent). Call it from your channel's settings row:
///
///     Button("Privacy choices") { CookiePandaPreferences.open() }
///
/// Every `.cookiePanda(...)` container re-opens its consent UI. The SDK also
/// renders a focusable "Privacy choices" pill for you — pass
/// `resurfaceControl: false` if your app prefers only its own settings entry.
public enum CookiePandaPreferences {
    static let openNotification = Notification.Name("app.cookiepanda.openPreferences")

    public static func open() {
        NotificationCenter.default.post(name: openNotification, object: nil)
    }
}

/// The floating resurface control for the 10-foot UI: a remote-focusable pill
/// pinned bottom-leading. Focus fills it, matching the banner's button style.
public struct ResurfaceControl: View {
    let config: BannerConfig
    let action: () -> Void

    public init(config: BannerConfig, action: @escaping () -> Void) {
        self.config = config
        self.action = action
    }

    public var body: some View {
        VStack {
            Spacer()
            HStack {
                Button(config.privacyChoicesText, action: action)
                    .buttonStyle(TVConsentButtonStyle(config: config, onDark: true))
                Spacer()
            }
        }
        .padding(60)
    }
}

/// The view modifier app authors actually call. Wrap your root view:
///
///   WindowGroup {
///       MyHomeView()
///           .cookiePanda(token: "cp_xxx",
///                        apiBaseUrl: URL(string: "https://edge.example.com")!)
///   }
public struct CookiePandaModifier: ViewModifier {
    let token: String
    let apiBaseUrl: URL
    let localeOverride: String?
    let rememberDecision: Bool
    let knownAge: Int?
    let knownChild: Bool
    let coppaMinAge: Int
    let resurfaceControl: Bool
    let onChange: ((ConsentCategories) -> Void)?
    let banner: CustomBannerRenderer?

    /// `banner`: your own layer 1 (Enterprise, `custom_banner`). See
    /// ``CustomBannerContent`` and the README, "Your own banner".
    public init(
        token: String,
        apiBaseUrl: URL,
        localeOverride: String? = nil,
        rememberDecision: Bool = true,
        knownAge: Int? = nil,
        knownChild: Bool = false,
        coppaMinAge: Int = 13,
        resurfaceControl: Bool = true,
        onChange: ((ConsentCategories) -> Void)? = nil,
        banner: CustomBannerRenderer? = nil
    ) {
        self.token = token
        self.apiBaseUrl = apiBaseUrl
        self.localeOverride = localeOverride
        self.rememberDecision = rememberDecision
        self.knownAge = knownAge
        self.knownChild = knownChild
        self.coppaMinAge = coppaMinAge
        self.resurfaceControl = resurfaceControl
        self.onChange = onChange
        self.banner = banner
    }

    public func body(content: Content) -> some View {
        CookiePandaContainer(
            child: content,
            token: token,
            apiBaseUrl: apiBaseUrl,
            localeOverride: localeOverride,
            rememberDecision: rememberDecision,
            knownAge: knownAge,
            knownChild: knownChild,
            coppaMinAge: coppaMinAge,
            resurfaceControl: resurfaceControl,
            onChange: onChange,
            customBanner: banner
        )
    }
}

public extension View {
    /// Wrap your root view. `knownAge`/`knownChild` are the COPPA auto-flag:
    /// when the host already knows the age (e.g. a streaming profile), pass it
    /// and the SDK applies the outcome with no gate. Change `knownAge` on a
    /// profile switch to re-apply live (the `setAge` equivalent).
    /// `resurfaceControl` shows the focusable "Privacy choices" pill once a
    /// decision exists (TCF v2.2 #31/#32). Set it false if your app has its own
    /// settings entry — call `CookiePandaPreferences.open()` from there instead.
    func cookiePanda(
        token: String,
        apiBaseUrl: URL,
        locale: String? = nil,
        rememberDecision: Bool = true,
        knownAge: Int? = nil,
        knownChild: Bool = false,
        coppaMinAge: Int = 13,
        resurfaceControl: Bool = true,
        onChange: ((ConsentCategories) -> Void)? = nil
    ) -> some View {
        modifier(CookiePandaModifier(
            token: token, apiBaseUrl: apiBaseUrl,
            localeOverride: locale, rememberDecision: rememberDecision,
            knownAge: knownAge, knownChild: knownChild, coppaMinAge: coppaMinAge,
            resurfaceControl: resurfaceControl,
            onChange: onChange
        ))
    }

    /// The same, with your own layer 1 (Enterprise, feature `custom_banner`):
    ///
    ///     MyHomeView().cookiePanda(token: "cp_xxx", apiBaseUrl: edge) { content, actions in
    ///         MyConsentBanner(content: content, actions: actions)
    ///     }
    ///
    /// `banner` draws layer 1 only, and only when the loaded config says
    /// `custom_ui_allowed`; otherwise the standard banner shows (one warning is
    /// logged). The SDK keeps layer 2, the decision, the "Choose on your phone"
    /// waiting screen and Privacy choices. Your view handles focus and calls
    /// `actions.close()` from `.onExitCommand`. Show `content.message` in full,
    /// the purposes and the vendor link under the TCF, and Accept all / Reject
    /// all equally prominent.
    func cookiePanda<Banner: View>(
        token: String,
        apiBaseUrl: URL,
        locale: String? = nil,
        rememberDecision: Bool = true,
        knownAge: Int? = nil,
        knownChild: Bool = false,
        coppaMinAge: Int = 13,
        resurfaceControl: Bool = true,
        onChange: ((ConsentCategories) -> Void)? = nil,
        @ViewBuilder banner: @escaping (CustomBannerContent, CustomBannerActions) -> Banner
    ) -> some View {
        modifier(CookiePandaModifier(
            token: token, apiBaseUrl: apiBaseUrl,
            localeOverride: locale, rememberDecision: rememberDecision,
            knownAge: knownAge, knownChild: knownChild, coppaMinAge: coppaMinAge,
            resurfaceControl: resurfaceControl,
            onChange: onChange,
            banner: { content, actions in AnyView(banner(content, actions)) }
        ))
    }
}

// MARK: - container

struct CookiePandaContainer<Child: View>: View {
    let child: Child
    let token: String
    let apiBaseUrl: URL
    let localeOverride: String?
    let rememberDecision: Bool
    let knownAge: Int?
    let knownChild: Bool
    let coppaMinAge: Int
    let resurfaceControl: Bool
    let onChange: ((ConsentCategories) -> Void)?
    /// The app's own layer 1, if it registered one (Enterprise).
    let customBanner: CustomBannerRenderer?

    private var isKnownChild: Bool {
        knownChild || (knownAge.map { $0 < coppaMinAge } ?? false)
    }

    @State private var banner: BannerConfig = .init()
    @State private var ready = false
    @State private var showBanner = false

    @State private var remote: RemoteConfig?
    @State private var allVendors: [GvlVendor] = []
    @State private var allAtp: Set<Int> = []
    @State private var gvlVersion = 0
    /// GVL id→name maps so vendor disclosures read as words (#15/#19/#28).
    @State private var gvlNames = GvlNames()
    @State private var lang = "EN"
    @State private var showCustomize = false
    /// Layer-1 "See our N vendors" → open layer 2 straight on the vendor list.
    @State private var openVendorList = false
    /// A decision exists → the resurface control may be shown (#31/#32).
    @State private var decided = false
    @State private var configLoaded = false
    // "Choose on your phone" (behavior.tv_qr).
    @State private var pair: TvPairInfo?
    @State private var qrImage: Image?
    @State private var phoneWaiting = false
    @State private var backOnTV = false
    @State private var savedToast = false
    /// The "custom banner not allowed" warning is logged once.
    @State private var warnedCustomBanner = false
    /// The custom layer 1 was on screen: decisions are marked in the record.
    @State private var customBannerShown = false

    private var qrTexts: TvQrTexts {
        var t = TvQrTexts.forLanguage(lang.lowercased())
        t.privacyText = banner.privacyChoicesText
        return t
    }

    private var vendorIds: Set<Int> { Set(allVendors.map(\.id)) }
    /// nil while the GVL hasn't landed, so the copy omits the count clause
    /// instead of claiming "0 vendors".
    private var vendorCount: Int? { allVendors.isEmpty ? nil : allVendors.count }

    // consent-li mode (compliance.tcf_mode == "consent-li"): surface the LI
    // object controls and, on accept-all, leave every eligible LI established.
    private var liMode: Bool { remote?.liMode == true }
    private var liPurposes: Set<Int> {
        guard liMode else { return [] }
        return Set(TCFCatalog.liEligiblePurposes.filter { id in
            allVendors.contains { $0.legIntPurposes.contains(id) }
        })
    }
    private var liVendors: Set<Int> {
        guard liMode else { return [] }
        return Set(allVendors.filter { !$0.legIntPurposes.filter(TCFCatalog.liEligiblePurposes.contains).isEmpty }.map(\.id))
    }
    private func acceptAllSelection() -> TcfSelection {
        .acceptAll(allVendors: vendorIds, allAcProviders: allAtp,
                   liPurposes: liPurposes, liVendors: liVendors)
    }

    private var showResurface: Bool {
        ready && !showBanner && decided && resurfaceControl && banner.showResurfaceControl
    }

    var body: some View {
        // Read here, not only inside the cover's content closure: a @State the
        // body never reads doesn't re-render it, so the cover was built with the
        // stale value and "See our N partners" opened layer 2 at the top.
        let jumpToVendors = openVendorList
        ZStack {
            child
            if ready && showBanner && phoneWaiting && !showCustomize {
                TvWaitingView(config: banner, texts: qrTexts) { phoneWaiting = false; backOnTV = true }
                    .transition(.opacity)
            } else if ready && showBanner {
                // The standard banner, or the app's own layer 1 (Enterprise).
                layerOne
                    .transition(.opacity)
                    .fullScreenCover(isPresented: $showCustomize) {
                        CustomizeView(
                            config: banner,
                            vendors: allVendors,
                            names: gvlNames,
                            withLI: liMode,
                            openVendorList: jumpToVendors,
                            apiBaseUrl: apiBaseUrl,
                            locale: lang.lowercased(),
                            onSave: { purposes, sf, vendors, purposeLI, vendorLI in
                                showCustomize = false
                                let hasAd = !purposes.isDisjoint(with: [2, 3, 4, 5, 6, 11])
                                Task { await commit(TcfSelection(
                                    purposes: purposes, specialFeatures: sf, vendors: vendors,
                                    acProviders: hasAd ? allAtp : [],
                                    purposeLI: purposeLI, vendorLI: vendorLI)) }
                            },
                            onAcceptAll: {
                                showCustomize = false
                                Task { await commit(acceptAllSelection()) }
                            },
                            onClose: { showCustomize = false }
                        )
                    }
            }
            // Withdrawal must be as easy as consent (TCF v2.2 #31/#32).
            if showResurface {
                ResurfaceControl(config: banner) { Task { await reopen() } }
                    .transition(.opacity)
            }
            if savedToast {
                TvSavedToast(texts: qrTexts).transition(.opacity)
            }
        }
        .task { await bootstrap() }
        // While the banner is up, keep a pairing code on screen and poll it.
        .task(id: ready && showBanner) { await runPairing() }
        // Host-app settings entry: CookiePandaPreferences.open().
        .onReceive(NotificationCenter.default.publisher(for: CookiePandaPreferences.openNotification)) { _ in
            Task { await reopen() }
        }
        // Profile switch → re-apply the age outcome live (the `setAge` equivalent).
        .onChange(of: knownAge) { _ in Task { await bootstrap() } }
        .onChange(of: knownChild) { _ in Task { await bootstrap() } }
    }

    // MARK: - layer 1 (standard, or the app's own)

    private var customBannerMode: CustomBannerRules.Mode {
        CustomBannerRules.mode(hasRenderer: customBanner != nil, customUIAllowed: remote?.customUIAllowed)
    }

    private var usingCustomBanner: Bool { customBannerMode == .custom }

    @ViewBuilder private var layerOne: some View {
        if let render = customBanner, usingCustomBanner {
            // Layer 2 is a full-screen cover over it; the phone's waiting
            // screen replaces it (the branch above).
            render(customContent, customActions)
                .onAppear { customBannerShown = true }
        } else {
            CookiePandaBannerView(
                config: banner,
                vendorCount: vendorCount,
                // Layer 1 must name Purposes/Special Features with the GVL's own
                // names (check #7) — hand the fetched list to the view.
                gvlNames: gvlNames,
                onAcceptAll: { Task { await commit(acceptAllSelection()) } },
                onRejectAll: { Task { await commit(.rejectAll) } },
                onManage: { openVendorList = false; showCustomize = true },
                // TCF v2.2 #6 — direct route to the vendor list.
                onShowVendors: allVendors.isEmpty ? nil : { openVendorList = true; showCustomize = true },
                qr: pair,
                qrImage: qrImage,
                qrTexts: pair == nil ? nil : qrTexts
            )
        }
    }

    /// Exactly the text the standard banner shows, and the current phone code.
    private var customContent: CustomBannerContent {
        CustomBannerContent.make(
            config: banner,
            tcf: remote?.tcfApplies == true,
            vendorCount: vendorCount,
            gvlNames: gvlNames,
            hasVendorList: !allVendors.isEmpty,
            reopened: decided,
            locale: lang.lowercased(),
            qr: CustomBannerQr.make(pair: pair, texts: qrTexts, image: qrImage)
        )
    }

    /// The same handlers as the standard buttons.
    private var customActions: CustomBannerActions {
        CustomBannerActions(
            acceptAll: { Task { await commit(acceptAllSelection()) } },
            rejectAll: { Task { await commit(.rejectAll) } },
            customize: { openVendorList = false; showCustomize = true },
            showVendors: {
                guard !allVendors.isEmpty else {
                    CustomBannerRules.log.debug("showVendors(): no vendor list to open (vendorsText is nil)")
                    return
                }
                openVendorList = true; showCustomize = true
            },
            close: {
                switch CustomBannerRules.closeOutcome(reopened: decided) {
                case .rejectAll: Task { await commit(.rejectAll) }
                case .keepDecision: showCustomize = false; withAnimation { showBanner = false }
                }
            }
        )
    }

    private func warnIfCustomBannerNotAllowed() {
        guard customBannerMode == .standardNotAllowed, !warnedCustomBanner else { return }
        warnedCustomBanner = true
        CustomBannerRules.log.warning("\(CustomBannerRules.notAllowedWarning, privacy: .public)")
    }

    private func bootstrap() async {
        let child = isKnownChild
        // A known child is always re-evaluated — a kid profile must lock down
        // even after a prior decision; adults with a stored decision skip.
        if !child, rememberDecision, CookiePandaStorage.loadConsent() != nil {
            decided = true
            // Still load config when the resurface pill is on: it needs the
            // tenant copy/colours and a press must land on real vendors.
            if resurfaceControl { await loadConfig() }
            ready = true; showBanner = false
            return
        }

        await loadConfig()

        if child {
            // Auto-pass: child → lock everything to necessary-only, no banner.
            await commit(.rejectAll)
            ready = true; showBanner = false
            return
        }

        ready = true
        showBanner = true
    }

    /// Fetch remote config + the disclosed GVL/ATP sets and localise the copy.
    private func loadConfig() async {
        let api = CookiePandaAPI(baseUrl: apiBaseUrl)
        var fetched: RemoteConfig?
        do { fetched = try await api.fetchConfig(token: token) } catch { /* defaults */ }
        remote = fetched

        var b = fetched?.banner ?? BannerConfig()
        let locale = Translations.normalize(
            localeOverride ?? Locale.current.language.languageCode?.identifier
        )
        lang = locale.uppercased()
        let bundled = Translations.forLocale(locale)
        let customer = fetched?.translations[locale] ?? [:]
        for (k, v) in bundled { apply(&b, key: k, value: v) }
        // The customer MAY write their own layer-1 disclosure — they need to, to
        // translate it and to match their voice. What they may not do is drop one
        // of its seven mandatory items (checks #3/#4/#5/#8/#9/#12), so the admin
        // API validates the wording element by element and refuses to store copy
        // that is missing any of them.
        //
        // This is the belt to that braces: settings saved before those rules
        // existed are still out there. `{vendors}` is the machine-checkable marker
        // of a real disclosure — the validator requires it (a hardcoded number
        // goes stale, check #12), and the old marketing defaults never had it. No
        // marker under TCF means the copy predates validation, so we fall back to
        // our own compliant wording rather than render whatever it says.
        let tcfApplies = fetched?.tcfApplies == true
        for (k, v) in customer {
            if tcfApplies && k == "message" && !v.contains("{vendors}") { continue }
            apply(&b, key: k, value: v)
        }
        // The bar has no room for the TCF notice and the purposes box: under
        // TCF it is drawn as the bottom panel (same rule as every TV SDK).
        b.tvLayout = b.tvLayout.resolved(tcfApplies: tcfApplies)
        banner = b
        warnIfCustomBannerNotAllowed()

        // Disclose the full vendor + ad-partner sets in TCF jurisdictions.
        if fetched?.tcfApplies == true {
            if let gvl = try? await api.fetchGVL(gvlUrl: fetched?.gvlUrl) {
                // Narrow the ~1,000-vendor GVL to the ones THIS property discloses.
                // Roku has always done this; tvOS did not, so an Apple TV app
                // announced "our 1013 third-party vendors" for a property
                // disclosing 12 — and signalled consent for all 1,013 on
                // Accept-all, inside the CTV environment IAB has approved.
                // An empty list means this property discloses NO vendors — never
                // the whole GVL. Falling back to it is what made a property with
                // no vendors announce "our 1170 partners" and consent to all of
                // them on Accept-all. Vendors only come from the customer's list.
                let disclosed = Set(fetched?.vendorIds ?? [])
                allVendors = gvl.vendors.filter { disclosed.contains($0.id) }
                gvlVersion = gvl.version
                gvlNames = gvl.names
            }
            if let atp = try? await api.fetchATP() { allAtp = atp }
        }
        configLoaded = true
    }

    /// Re-open the consent UI — the resurface pill and the public
    /// `CookiePandaPreferences.open()` both land here (TCF v2.2 #31/#32).
    private func reopen() async {
        if !configLoaded { await loadConfig() }
        openVendorList = false
        showCustomize = false
        ready = true
        withAnimation { showBanner = true }
    }

    private func apply(_ b: inout BannerConfig, key: String, value: String) {
        switch key {
        case "title":         b.title = value
        case "message":       b.message = value
        case "accept_text":   b.acceptText = value
        case "reject_text":   b.rejectText = value
        case "settings_text": b.settingsText = value
        case "save_text":     b.saveText = value
        case "vendors_text":  b.vendorsText = value
        case "privacy_text":  b.privacyChoicesText = value
        case "purposes_label": b.purposesLabel = value
        case "special_features_label": b.specialFeaturesLabel = value
        default: break
        }
    }

    /// Ten-minute codes renew, for an hour at most. Cancelled (by `.task(id:)`)
    /// as soon as the banner closes.
    private func runPairing() async {
        pair = nil; qrImage = nil; phoneWaiting = false; backOnTV = false
        guard ready, showBanner, remote?.tvQr != false else { return }
        let api = CookiePandaAPI(baseUrl: apiBaseUrl)
        let subject = CookiePandaStorage.getOrCreateSubjectId()
        var renewals = 0
        while !Task.isCancelled && renewals <= 6 {
            // Edge unreachable: no panel; the remote still works.
            guard let info = await api.createPair(token: token, deviceId: subject, locale: lang.lowercased()) else { return }
            qrImage = tvQrImage(await api.fetchData(info.qrUrl))
            pair = info
            var expired = false
            while !Task.isCancelled && !expired {
                try? await Task.sleep(nanoseconds: UInt64(info.pollInterval) * 1_000_000_000)
                if Task.isCancelled { return }
                guard let st = await api.pairStatus(code: info.code, secret: info.secret) else { continue }
                switch st.state {
                case "done":
                    pair = nil; phoneWaiting = false
                    if let r = st.result { await applyFromPhone(r) }
                    return
                case "expired":
                    expired = true
                case "scanned":
                    if !backOnTV && !showCustomize { withAnimation { phoneWaiting = true } }
                default:
                    break
                }
            }
            renewals += 1
            phoneWaiting = false; backOnTV = false
        }
        pair = nil; qrImage = nil
    }

    /// Apply what the viewer chose on their phone, exactly as a remote choice.
    private func applyFromPhone(_ r: TvPairResult) async {
        let c = r.categories
        let all = c.analytics && c.advertising && c.preferences
        let selection: TcfSelection
        if remote?.tcfApplies == true, let s = r.selection {
            selection = s
        } else {
            // Outside TCF the selection only feeds the categories; if the phone
            // saw no TCF (another country), map its categories onto the TV's.
            selection = all ? acceptAllSelection() : .rejectAll
        }
        showCustomize = false
        await commit(selection, categoriesOverride: c)
        withAnimation { savedToast = true }
        // Its own task: the pairing task is cancelled as the banner closes.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            withAnimation { savedToast = false }
        }
    }

    private func commit(_ selection: TcfSelection, categoriesOverride: ConsentCategories? = nil) async {
        let categories = categoriesOverride ?? selection.categories
        let r = remote
        var tc = ""
        var ac = ""

        if r?.tcfApplies == true {
            let strings = buildConsentStrings(
                selection: selection,
                cmpId: r?.cmpId ?? 0,
                cmpVersion: r?.cmpVersion ?? 1,
                consentLanguage: lang,
                publisherCountryCode: r?.country ?? "AA",
                vendorListVersion: gvlVersion > 0 ? gvlVersion : (r?.vendorListVersion ?? 0),
                disclosedVendors: vendorIds,
                disclosedAc: allAtp
            )
            tc = strings.tcString
            ac = strings.acString
            IABKeys.write(
                tcString: tc,
                addtlConsent: ac,
                gdprApplies: true,
                cmpId: r?.cmpId ?? 0,
                cmpVersion: r?.cmpVersion ?? 1,
                publisherCC: r?.country ?? "",
                // The TC String encodes legitimate interest, so the pre-parsed keys
                // MUST carry it too — technical check #4 is precisely that the
                // stored values match the string. These parameters default to
                // empty, so omitting them wrote all-zero LI while the string said
                // purposes 2/7/9/10 were established: two different answers from
                // one CMP, and vendors reading the keys saw no LI at all.
                purposeConsents: selection.purposes,
                purposeLegitimateInterests: selection.purposeLI,
                specialFeatureOptIns: selection.specialFeatures,
                vendorConsents: selection.vendors,
                vendorLegitimateInterests: selection.vendorLI
            )
        }

        // GPP: same sections + string as the web SDK; section 2 mirrors the TC string.
        let gpp = GppEncoder.build(
            sections: r?.gppSections ?? [],
            advertising: categories.advertising,
            analytics: categories.analytics,
            knownChild: isKnownChild,
            tcString: r?.tcfApplies == true ? tc : nil
        )
        IABGPPKeys.write(gpp, applicable: gpp.sectionIds)

        CookiePandaStorage.save(categories: categories)

        // Fan consent out to every App Attribution Partner SDK linked into the
        // app (AppsFlyer, Adjust, Firebase, …) — zero host code. CTV apps use
        // the same MMPs as mobile.
        AapForwarder.forward(DmaConsent.from(
            advertising: categories.advertising,
            analytics: categories.analytics,
            purposes: selection.purposes,
            gdprApplies: r?.tcfApplies == true,
            tcString: tc,
            acString: ac
        ))

        let subject = CookiePandaStorage.getOrCreateSubjectId()
        do {
            let api = CookiePandaAPI(baseUrl: apiBaseUrl)
            try await api.recordConsent(
                token: token,
                subjectId: subject,
                categories: categories,
                tcString: tc,
                acString: ac,
                gppString: gpp.gppString,
                gppSid: gpp.sectionIds,
                source: "ctv",
                userAgent: CustomBannerRules.userAgent("CookiePanda-tvOS/0.2", customUI: usingCustomBanner && customBannerShown)
            )
        } catch {
            // offline → stored locally, retried next launch
        }
        onChange?(categories)
        decided = true
        withAnimation { showBanner = false }
    }
}
