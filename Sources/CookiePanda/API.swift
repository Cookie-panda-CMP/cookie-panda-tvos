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
    /// TCF processing model. `true` (compliance.tcf_mode == "consent-li") surfaces
    /// per-purpose + per-vendor legitimate-interest OBJECT controls and emits the
    /// PurposesLITransparency + VendorLegitimateInterest signals. Default false =
    /// consent-only (every LI bitfield empty).
    public let liMode: Bool
}

public struct GvlVendor: Identifiable, Sendable {
    public let id: Int
    public let name: String
    /// Purposes the vendor asks consent for.
    public let purposes: [Int]
    public let policyUrl: String?
    /// Purposes the vendor relies on legitimate interest for.
    public let legIntPurposes: [Int]
    /// Device-storage disclosure (GVL v3 `usesCookies` / `cookieMaxAgeSeconds`).
    public let usesCookies: Bool
    public let cookieMaxAgeSeconds: Int?
    /// `dataRetention.stdRetention` — standard retention period, in days.
    public let stdRetention: Int?
    /// Declared data-category ids (GVL `dataCategories`).
    public let dataDeclaration: [Int]

    public init(
        id: Int,
        name: String,
        purposes: [Int],
        policyUrl: String?,
        legIntPurposes: [Int] = [],
        usesCookies: Bool = false,
        cookieMaxAgeSeconds: Int? = nil,
        stdRetention: Int? = nil,
        dataDeclaration: [Int] = []
    ) {
        self.id = id
        self.name = name
        self.purposes = purposes
        self.policyUrl = policyUrl
        self.legIntPurposes = legIntPurposes
        self.usesCookies = usesCookies
        self.cookieMaxAgeSeconds = cookieMaxAgeSeconds
        self.stdRetention = stdRetention
        self.dataDeclaration = dataDeclaration
    }

    /// One compact meta line for the layer-2 vendor row: legal bases, device
    /// storage duration, retention period and data categories (TCF v2.2 policy
    /// checks #17/#24/#27/#28). Fields the GVL omits are simply left out.
    public var disclosure: String {
        var bits = [String]()
        if !purposes.isEmpty { bits.append("Consent purposes: \(Self.ids(purposes))") }
        if !legIntPurposes.isEmpty {
            bits.append("Legitimate-interest purposes: \(Self.ids(legIntPurposes))")
        }
        if usesCookies {
            if let secs = cookieMaxAgeSeconds, secs > 0 {
                let days = max(1, Int((Double(secs) / 86400).rounded()))
                bits.append("Device storage: cookies, up to \(days) days")
            } else {
                bits.append("Device storage: cookies")
            }
        }
        if let std = stdRetention, std > 0 { bits.append("Data retention: \(std) days") }
        if !dataDeclaration.isEmpty { bits.append("Data categories: \(Self.ids(dataDeclaration))") }
        return bits.joined(separator: " · ")
    }

    private static func ids(_ v: [Int]) -> String { v.map(String.init).joined(separator: ", ") }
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
                // TCF v2.2 requires the vendor list to disclose legal bases,
                // storage duration, retention and data categories — all present
                // in the GVL v3 document we already fetch.
                let legInt = (v["legIntPurposes"] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? []
                let dataDecl = (v["dataDeclaration"] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? []
                let retention = (v["dataRetention"] as? [String: Any])?["stdRetention"] as? NSNumber
                list.append(GvlVendor(
                    id: id,
                    name: name,
                    purposes: purposes,
                    policyUrl: v["policyUrl"] as? String,
                    legIntPurposes: legInt,
                    usesCookies: (v["usesCookies"] as? NSNumber)?.boolValue ?? false,
                    cookieMaxAgeSeconds: (v["cookieMaxAgeSeconds"] as? NSNumber)?.intValue,
                    stdRetention: retention?.intValue,
                    dataDeclaration: dataDecl
                ))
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
            vendorsText: copy["vendors_text"] as? String ?? BannerConfig().vendorsText,
            privacyChoicesText: copy["privacy_text"] as? String ?? BannerConfig().privacyChoicesText,
            layout: BannerLayout(rawValue: behavior["layout"] as? String ?? "modal") ?? .modal,
            showReject: behavior["show_reject"] as? Bool ?? true,
            showSettings: behavior["show_settings"] as? Bool ?? false,
            // Branding is server-controlled (edge injects this at banner top level);
            // false only for a paid, branding-removed tenant. Defaults true.
            showPoweredBy: bannerRaw["show_powered_by"] as? Bool ?? true,
            respectGpc: behavior["respect_gpc"] as? Bool ?? true,
            // TCF v2.2 #31/#32 — the resurface control. On unless the tenant
            // provides its own settings entry.
            showResurfaceControl: behavior["show_resurface"] as? Bool ?? true,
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
            gvlUrl: compliance["gvl_url"] as? String,
            liMode: (compliance["tcf_mode"] as? String) == "consent-li"
        )
    }
}
