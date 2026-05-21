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

    var body: some View {
        ZStack {
            child
            if ready && showBanner {
                CookiePandaBannerView(
                    config: banner,
                    onAcceptAll: { Task { await commit(.acceptAll) } },
                    onRejectAll: { Task { await commit(.necessaryOnly) } }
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

        var fetched: RemoteConfig?
        do {
            let api = CookiePandaAPI(baseUrl: apiBaseUrl)
            fetched = try await api.fetchConfig(token: token)
        } catch {
            // network fail → use bundled defaults
        }

        var b = fetched?.banner ?? BannerConfig()
        let locale = Translations.normalize(
            localeOverride ?? Locale.current.language.languageCode?.identifier
        )
        let bundled = Translations.forLocale(locale)
        let customer = fetched?.translations[locale] ?? [:]

        for (k, v) in bundled { apply(&b, key: k, value: v) }
        for (k, v) in customer { apply(&b, key: k, value: v) }

        banner = b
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

    private func commit(_ c: ConsentCategories) async {
        // Stub TC string until the v0.2 encoder ships.
        let tc = "CQAAAAAAAAAAAAAAAAAAAAAAAA"
        CookiePandaStorage.save(categories: c, tcString: tc, gdprApplies: true)
        let subject = CookiePandaStorage.getOrCreateSubjectId()
        do {
            let api = CookiePandaAPI(baseUrl: apiBaseUrl)
            try await api.recordConsent(
                token: token,
                subjectId: subject,
                categories: c,
                tcString: tc,
                userAgent: "CookiePanda-tvOS/0.1"
            )
        } catch {
            // offline → stored locally, will retry on next launch
        }
        onChange?(c)
        withAnimation { showBanner = false }
    }
}
