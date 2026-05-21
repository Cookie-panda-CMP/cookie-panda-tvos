import Foundation

public struct RemoteConfig: Sendable {
    public let banner: BannerConfig
    public let translations: [String: [String: String]]
}

public enum CookiePandaAPIError: Error {
    case badResponse(Int)
    case decoding
    case network(Error)
}

public actor CookiePandaAPI {
    public let baseUrl: URL
    private let session: URLSession

    public init(baseUrl: URL, session: URLSession = .shared) {
        self.baseUrl = baseUrl
        self.session = session
    }

    public func fetchConfig(token: String) async throws -> RemoteConfig {
        let url = baseUrl
            .appendingPathComponent("v1/config")
            .appendingPathComponent(token)
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw CookiePandaAPIError.badResponse(
                    (response as? HTTPURLResponse)?.statusCode ?? -1
                )
            }
            return try decodeConfig(from: data)
        } catch let e as CookiePandaAPIError {
            throw e
        } catch {
            throw CookiePandaAPIError.network(error)
        }
    }

    public func recordConsent(
        token: String,
        subjectId: String,
        categories: ConsentCategories,
        tcString: String,
        userAgent: String? = nil
    ) async throws {
        let url = baseUrl.appendingPathComponent("v1/consents")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        let body: [String: Any] = [
            "website_token": token,
            "app_token": token,
            "source": "tvos",
            "subject_id": subjectId,
            "categories": [
                "necessary": categories.necessary,
                "analytics": categories.analytics,
                "advertising": categories.advertising,
                "preferences": categories.preferences,
            ],
            "tcf_string": tcString,
            "user_agent": userAgent as Any,
            "idempotency_key": "\(subjectId):\(ISO8601DateFormatter().string(from: Date()))",
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body.compactMapValues { $0 })

        _ = try await session.data(for: req)
    }

    private func decodeConfig(from data: Data) throws -> RemoteConfig {
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CookiePandaAPIError.decoding
        }
        let bannerRaw = raw["banner"] as? [String: Any] ?? [:]
        let copy = bannerRaw["copy"] as? [String: Any] ?? [:]
        let colors = bannerRaw["colors"] as? [String: Any] ?? [:]
        let behavior = bannerRaw["behavior"] as? [String: Any] ?? [:]

        let banner = BannerConfig(
            title: copy["title"] as? String ?? "We use cookies",
            message: copy["message"] as? String ?? "",
            acceptText: copy["accept_text"] as? String ?? "Accept all",
            rejectText: copy["reject_text"] as? String ?? "Reject all",
            settingsText: copy["settings_text"] as? String ?? "Customize",
            saveText: copy["save_text"] as? String ?? "Save preferences",
            layout: BannerLayout(rawValue: behavior["layout"] as? String ?? "modal") ?? .modal,
            showReject: behavior["show_reject"] as? Bool ?? true,
            showSettings: behavior["show_settings"] as? Bool ?? false,
            respectGpc: behavior["respect_gpc"] as? Bool ?? true,
            primaryColor:        .hex(colors["primary"] as? String,        fallback: .init(r: 99,  g: 102, b: 241)),
            primaryTextColor:    .hex(colors["primary_text"] as? String,   fallback: .init(r: 255, g: 255, b: 255)),
            backgroundColor:     .hex(colors["background"] as? String,     fallback: .init(r: 255, g: 255, b: 255)),
            backgroundDarkColor: .hex(colors["background_dark"] as? String, fallback: .init(r: 11, g: 11, b: 14)),
            textColor:           .hex(colors["text"] as? String,            fallback: .init(r: 10, g: 10, b: 12)),
            textDarkColor:       .hex(colors["text_dark"] as? String,       fallback: .init(r: 250, g: 250, b: 250))
        )

        var translations: [String: [String: String]] = [:]
        if let t = copy["translations"] as? [String: [String: String]] {
            translations = t
        } else if let t = copy["translations"] as? [String: Any] {
            for (k, v) in t {
                if let v = v as? [String: String] { translations[k] = v }
            }
        }

        return RemoteConfig(banner: banner, translations: translations)
    }
}
