import Foundation
import SwiftUI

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
    let onChange: ((ConsentCategories) -> Void)?

    public init(
        token: String,
        apiBaseUrl: URL,
        localeOverride: String? = nil,
        rememberDecision: Bool = true,
        onChange: ((ConsentCategories) -> Void)? = nil
    ) {
        self.token = token
        self.apiBaseUrl = apiBaseUrl
        self.localeOverride = localeOverride
        self.rememberDecision = rememberDecision
        self.onChange = onChange
    }

    public func body(content: Content) -> some View {
        CookiePandaContainer(
            child: content,
            token: token,
            apiBaseUrl: apiBaseUrl,
            localeOverride: localeOverride,
            rememberDecision: rememberDecision,
            onChange: onChange
        )
    }
}

public extension View {
    func cookiePanda(
        token: String,
        apiBaseUrl: URL,
        locale: String? = nil,
        rememberDecision: Bool = true,
        onChange: ((ConsentCategories) -> Void)? = nil
    ) -> some View {
        modifier(CookiePandaModifier(
            token: token, apiBaseUrl: apiBaseUrl,
            localeOverride: locale, rememberDecision: rememberDecision,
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
    let onChange: ((ConsentCategories) -> Void)?

    @State private var banner: BannerConfig = .init()
    @State private var ready = false
    @State private var showBanner = false

    @State private var remote: RemoteConfig?
    @State private var allVendors: Set<Int> = []
    @State private var allAtp: Set<Int> = []
    @State private var gvlVersion = 0
    @State private var lang = "EN"

    var body: some View {
        ZStack {
            child
            if ready && showBanner {
                CookiePandaBannerView(
                    config: banner,
                    onAcceptAll: { Task { await commit(.acceptAll(allVendors: allVendors, allAcProviders: allAtp)) } },
                    onRejectAll: { Task { await commit(.rejectAll) } }
                )
                .transition(.opacity)
            }
        }
        .task { await bootstrap() }
    }

    private func bootstrap() async {
        if rememberDecision, CookiePandaStorage.loadConsent() != nil {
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
                disclosedVendors: allVendors,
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
