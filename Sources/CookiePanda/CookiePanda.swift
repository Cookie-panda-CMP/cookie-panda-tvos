import Foundation
import SwiftUI

/// Cookie Panda tvOS SDK version (also the recommended SwiftPM release tag).
public enum CookiePandaSDK {
    public static let version = "0.3.3"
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
    let onChange: ((ConsentCategories) -> Void)?

    public init(
        token: String,
        apiBaseUrl: URL,
        localeOverride: String? = nil,
        rememberDecision: Bool = true,
        knownAge: Int? = nil,
        knownChild: Bool = false,
        coppaMinAge: Int = 13,
        onChange: ((ConsentCategories) -> Void)? = nil
    ) {
        self.token = token
        self.apiBaseUrl = apiBaseUrl
        self.localeOverride = localeOverride
        self.rememberDecision = rememberDecision
        self.knownAge = knownAge
        self.knownChild = knownChild
        self.coppaMinAge = coppaMinAge
        self.onChange = onChange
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
            onChange: onChange
        )
    }
}

public extension View {
    /// Wrap your root view. `knownAge`/`knownChild` are the COPPA auto-flag:
    /// when the host already knows the age (e.g. a streaming profile), pass it
    /// and the SDK applies the outcome with no gate. Change `knownAge` on a
    /// profile switch to re-apply live (the `setAge` equivalent).
    func cookiePanda(
        token: String,
        apiBaseUrl: URL,
        locale: String? = nil,
        rememberDecision: Bool = true,
        knownAge: Int? = nil,
        knownChild: Bool = false,
        coppaMinAge: Int = 13,
        onChange: ((ConsentCategories) -> Void)? = nil
    ) -> some View {
        modifier(CookiePandaModifier(
            token: token, apiBaseUrl: apiBaseUrl,
            localeOverride: locale, rememberDecision: rememberDecision,
            knownAge: knownAge, knownChild: knownChild, coppaMinAge: coppaMinAge,
            onChange: onChange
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
    let onChange: ((ConsentCategories) -> Void)?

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
    @State private var lang = "EN"
    @State private var showCustomize = false

    private var vendorIds: Set<Int> { Set(allVendors.map(\.id)) }

    var body: some View {
        ZStack {
            child
            if ready && showBanner {
                CookiePandaBannerView(
                    config: banner,
                    onAcceptAll: { Task { await commit(.acceptAll(allVendors: vendorIds, allAcProviders: allAtp)) } },
                    onRejectAll: { Task { await commit(.rejectAll) } },
                    onManage: { showCustomize = true }
                )
                .transition(.opacity)
                .fullScreenCover(isPresented: $showCustomize) {
                    CustomizeView(
                        config: banner,
                        vendors: allVendors,
                        onSave: { purposes, sf, vendors in
                            showCustomize = false
                            let hasAd = !purposes.isDisjoint(with: [2, 3, 4, 5, 6, 11])
                            Task { await commit(TcfSelection(
                                purposes: purposes, specialFeatures: sf, vendors: vendors,
                                acProviders: hasAd ? allAtp : [])) }
                        },
                        onAcceptAll: {
                            showCustomize = false
                            Task { await commit(.acceptAll(allVendors: vendorIds, allAcProviders: allAtp)) }
                        },
                        onClose: { showCustomize = false }
                    )
                }
            }
        }
        .task { await bootstrap() }
        // Profile switch → re-apply the age outcome live (the `setAge` equivalent).
        .onChange(of: knownAge) { _ in Task { await bootstrap() } }
        .onChange(of: knownChild) { _ in Task { await bootstrap() } }
    }

    private func bootstrap() async {
        let child = isKnownChild
        // A known child is always re-evaluated — a kid profile must lock down
        // even after a prior decision; adults with a stored decision skip.
        if !child, rememberDecision, CookiePandaStorage.loadConsent() != nil {
            ready = true; showBanner = false
            return
        }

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
        for (k, v) in customer { apply(&b, key: k, value: v) }
        banner = b

        // Disclose the full vendor + ad-partner sets in TCF jurisdictions.
        if fetched?.tcfApplies == true {
            if let gvl = try? await api.fetchGVL(gvlUrl: fetched?.gvlUrl) {
                allVendors = gvl.vendors
                gvlVersion = gvl.version
            }
            if let atp = try? await api.fetchATP() { allAtp = atp }
        }

        if child {
            // Auto-pass: child → lock everything to necessary-only, no banner.
            await commit(.rejectAll)
            ready = true; showBanner = false
            return
        }

        ready = true
        showBanner = true
    }

    private func apply(_ b: inout BannerConfig, key: String, value: String) {
        switch key {
        case "title":         b.title = value
        case "message":       b.message = value
        case "accept_text":   b.acceptText = value
        case "reject_text":   b.rejectText = value
        case "settings_text": b.settingsText = value
        case "save_text":     b.saveText = value
        default: break
        }
    }

    private func commit(_ selection: TcfSelection) async {
        let categories = selection.categories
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
                purposeConsents: selection.purposes,
                specialFeatureOptIns: selection.specialFeatures,
                vendorConsents: selection.vendors
            )
        }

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
                source: "ctv",
                userAgent: "CookiePanda-tvOS/0.2"
            )
        } catch {
            // offline → stored locally, retried next launch
        }
        onChange?(categories)
        withAnimation { showBanner = false }
    }
}
