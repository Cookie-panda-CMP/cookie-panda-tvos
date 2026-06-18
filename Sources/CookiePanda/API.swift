import Foundation

public struct RemoteConfig: Sendable {
    public let banner: BannerConfig
    public let translations: [String: [String: String]]
    public let cmpId: Int
    public let cmpVersion: Int
    public let vendorListVersion: Int
    public let country: String?
    public let tcfApplies: Bool
    public let gvlUrl: String?
}

public struct GvlVendor: Identifiable, Sendable {
    public let id: Int
    public let name: String
    public let purposes: [Int]
    public let policyUrl: String?

    public init(id: Int, name: String, purposes: [Int], policyUrl: String?) {
        self.id = id
        self.name = name
        self.purposes = purposes
        self.policyUrl = policyUrl
    }
}

public enum CookiePandaAPIError: Error {
    case badResponse(Int)
    case decoding
    case network(Error)
}

// EU/EEA + UK + Switzerland — where the IAB TCF applies.
private let tcfCountries: Set<String> = [
    "AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "ES", "FI", "FR", "GB", "GR",
    "HR", "HU", "IE", "IS", "IT", "LI", "LT", "LU", "LV", "MT", "NL", "NO", "PL",
    "PT", "RO", "SE", "SI", "SK", "CH", "UK",
]
private let defaultGvlUrl = "https://vendor-list.consensu.org/v3/vendor-list.json"

public actor CookiePandaAPI {
    public let baseUrl: URL
    private let session: URLSession

    public init(baseUrl: URL, session: URLSession = .shared) {
        self.baseUrl = baseUrl
        self.session = session
    }

    public func fetchConfig(token: String, platform: String = "tv") async throws -> RemoteConfig {
        let base = baseUrl.appendingPathComponent("v1/config").appendingPathComponent(token)
        var comps = URLComponents(url: base, resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "platform", value: platform)]
        let url = comps?.url ?? base
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw CookiePandaAPIError.badResponse((response as? HTTPURLResponse)?.statusCode ?? -1)
            }
            return try decodeConfig(from: data)
        } catch let e as CookiePandaAPIError {
            throw e
        } catch {
            throw CookiePandaAPIError.network(error)
        }
    }

    /// Global Vendor List → (version, live vendor ids).
    public func fetchGVL(gvlUrl: String?) async throws -> (version: Int, vendors: [GvlVendor]) {
        let url = URL(string: (gvlUrl?.isEmpty == false ? gvlUrl! : defaultGvlUrl)) ?? URL(string: defaultGvlUrl)!
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CookiePandaAPIError.decoding
        }
        let version = (raw["vendorListVersion"] as? NSNumber)?.intValue ?? 0
        var list = [GvlVendor]()
        if let vendors = raw["vendors"] as? [String: Any] {
            for (key, value) in vendors {
                guard let id = Int(key), let v = value as? [String: Any], v["deletedDate"] == nil else { continue }
                let name = v["name"] as? String ?? "Vendor \(id)"
                let purposes = (v["purposes"] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? []
                list.append(GvlVendor(id: id, name: name, purposes: purposes, policyUrl: v["policyUrl"] as? String))
            }
        }
        list.sort { $0.name.lowercased() < $1.name.lowercased() }
        return (version, list)
    }

    /// Google ATP provider ids from the edge mirror.
    public func fetchATP() async throws -> Set<Int> {
        let url = baseUrl.appendingPathComponent("v1/ac-providers.json")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CookiePandaAPIError.decoding
        }
        var ids = Set<Int>()
        if let providers = raw["providers"] as? [[String: Any]] {
            for p in providers {
                if let id = (p["id"] as? NSNumber)?.intValue { ids.insert(id) }
            }
        }
        return ids
    }

    public func recordConsent(
        token: String,
        subjectId: String,
        categories: ConsentCategories,
        tcString: String,
        acString: String? = nil,
        source: String = "ctv",
        userAgent: String? = nil
    ) async throws {
        let url = baseUrl.appendingPathComponent("v1/consents")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")

        var body: [String: Any] = [
            "app_token": token,
            "source": source,
            "subject_id": subjectId,
            "categories": [
                "necessary": categories.necessary,
                "analytics": categories.analytics,
                "advertising": categories.advertising,
                "preferences": categories.preferences,
            ],
            "idempotency_key": "\(subjectId):\(ISO8601DateFormatter().string(from: Date()))",
        ]
        if !tcString.isEmpty { body["tcf_string"] = tcString }
        if let ac = acString, !ac.isEmpty { body["gac_string"] = ac }
        if let ua = userAgent { body["user_agent"] = ua }
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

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
        let compliance = raw["compliance"] as? [String: Any] ?? [:]

        let mono = ColorRGB(r: 21, g: 23, b: 28)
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
            // Branding is server-controlled (edge injects this at banner top level);
            // false only for a paid, branding-removed tenant. Defaults true.
            showPoweredBy: bannerRaw["show_powered_by"] as? Bool ?? true,
            respectGpc: behavior["respect_gpc"] as? Bool ?? true,
            primaryColor:        .hex(colors["primary"] as? String,         fallback: mono),
            primaryTextColor:    .hex(colors["primary_text"] as? String,    fallback: .init(r: 255, g: 255, b: 255)),
            backgroundColor:     .hex(colors["background"] as? String,      fallback: .init(r: 255, g: 255, b: 255)),
            backgroundDarkColor: .hex(colors["background_dark"] as? String, fallback: mono),
            textColor:           .hex(colors["text"] as? String,            fallback: .init(r: 10, g: 10, b: 12)),
            textDarkColor:       .hex(colors["text_dark"] as? String,       fallback: .init(r: 250, g: 250, b: 250))
        )

        var translations: [String: [String: String]] = [:]
        if let t = copy["translations"] as? [String: [String: String]] {
            translations = t
        } else if let t = copy["translations"] as? [String: Any] {
            for (k, v) in t where v is [String: String] {
                translations[k] = v as? [String: String]
            }
        }

        let country = (raw["country"] as? String)?.uppercased()
        let jurisdiction = compliance["jurisdiction"] as? String
        let tcfApplies = jurisdiction == "gdpr" || (country != nil && tcfCountries.contains(country!))

        return RemoteConfig(
            banner: banner,
            translations: translations,
            cmpId: (raw["cmp_id"] as? NSNumber)?.intValue ?? 0,
            cmpVersion: (raw["cmp_version"] as? NSNumber)?.intValue ?? 1,
            vendorListVersion: (raw["vendor_list_version"] as? NSNumber)?.intValue ?? 0,
            country: country,
            tcfApplies: tcfApplies,
            gvlUrl: compliance["gvl_url"] as? String
        )
    }
}
