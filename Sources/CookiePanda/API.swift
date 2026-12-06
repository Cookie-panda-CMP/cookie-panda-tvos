import Foundation

public struct RemoteConfig: Sendable {
    public let banner: BannerConfig
    public let translations: [String: [String: String]]
    public let cmpId: Int
    public let cmpVersion: Int
    public let vendorListVersion: Int
    public let country: String?
    /// ISO-3166-2 subdivision without the country prefix (e.g. "CA" for California).
    public let region: String?
    public let tcfApplies: Bool
    /// GPP section ids that apply to this visitor (empty = no GPP).
    public let gppSections: [Int]
    public let gvlUrl: String?
    /// The GVL vendor ids THIS property discloses (`vendor_ids` in /v1/config).
    ///
    /// The GVL ships ~1,000 vendors; a publisher discloses a curated handful. The
    /// SDK MUST narrow to this set: the count on layer 1 is a policy claim
    /// (check #12), and every id here lands in the TC string's disclosedVendors
    /// segment and in vendorConsents on Accept-all.
    ///
    /// Empty means "config did not say" — fall back to the whole GVL rather than
    /// disclosing nothing, since a banner with zero vendors is its own failure.
    public let vendorIds: Set<Int>
    /// TCF processing model. `true` (compliance.tcf_mode == "consent-li") surfaces
    /// per-purpose + per-vendor legitimate-interest OBJECT controls and emits the
    /// PurposesLITransparency + VendorLegitimateInterest signals. Default false =
    /// consent-only (every LI bitfield empty).
    public let liMode: Bool
    /// `behavior.tv_qr`: the banner shows the "Choose on your phone" QR code.
    public var tvQr: Bool = true
    /// Top-level `custom_ui_allowed`: the app may draw its own layer 1 (the
    /// tenant has `custom_banner` and has not switched it off). Missing = false.
    public var customUIAllowed: Bool = false
}

/// GVL id → human-readable name maps, so the vendor disclosure reads as words
/// rather than numbers (IAB policy checks #15/#19/#28).
public struct GvlNames: Sendable {
    public var purposes: [Int: String] = [:]
    public var specialPurposes: [Int: String] = [:]
    public var features: [Int: String] = [:]
    public var specialFeatures: [Int: String] = [:]
    public var dataCategories: [Int: String] = [:]

    /// Standard user-friendly TEXT and illustrations for each purpose / special
    /// feature, straight from the GVL.
    ///
    /// TCF Policy Appendix B(b) requires the *standard* text, and the GVL is the
    /// only place it is authoritative. Bundling a copy is what let Special Feature
    /// 2 go stale when GVL v172 renamed it — so these win over ``TCFCatalog``
    /// whenever the fetch succeeded, and the bundle is the offline fallback only.
    public var purposeDescriptions: [Int: String] = [:]
    public var purposeIllustrations: [Int: [String]] = [:]
    public var specialFeatureDescriptions: [Int: String] = [:]
    public var specialFeatureIllustrations: [Int: [String]] = [:]

    /// GVL Stack id → name. A Stack may be shown on layer 1 in place of its
    /// purposes only when the purposes it covers exactly match what we disclose.
    public var stacks: [Int: String] = [:]

    public init() {}

    /// True when a GVL fetch actually populated this — callers fall back to the
    /// bundled catalog when false.
    public var isPopulated: Bool { !purposes.isEmpty }
}

public struct GvlVendor: Identifiable, Sendable {
    public let id: Int
    public let name: String
    /// Purposes the vendor asks consent for.
    public let purposes: [Int]
    /// Deprecated pre-v2.2 single privacy URL; modern GVL uses `urls` below.
    public let policyUrl: String?
    /// v2.2+ per-language vendor URLs: `privacy` (policy check #19) and
    /// `legIntClaim`, the legitimate-interest explanation (#26).
    public let urls: [(langId: String, privacy: String?, legIntClaim: String?)]
    /// Purposes the vendor relies on legitimate interest for.
    public let legIntPurposes: [Int]
    public let specialPurposes: [Int]
    public let features: [Int]
    public let specialFeatures: [Int]
    /// Device-storage disclosure (GVL v3 `usesCookies` / `cookieMaxAgeSeconds`).
    public let usesCookies: Bool
    public let cookieMaxAgeSeconds: Int?
    /// Whether the vendor refreshes the storage duration (#24).
    public let cookieRefresh: Bool
    /// Vendor also stores/accesses by means other than cookies (#24).
    public let usesNonCookieAccess: Bool
    /// The vendor's additional purpose-specific storage disclosure (#24).
    public let deviceStorageDisclosureUrl: String?
    /// `dataRetention.stdRetention` — standard retention period, in days.
    public let stdRetention: Int?
    /// `dataRetention.purposes` — per-purpose retention. Required because some
    /// vendors declare `stdRetention: 0` and ONLY these (#19/#27).
    public let purposeRetention: [Int: Int]
    /// `dataRetention.specialPurposes` — per-special-purpose retention, in days.
    public let specialPurposeRetention: [Int: Int]
    /// Declared data-category ids (GVL `dataCategories`).
    public let dataDeclaration: [Int]

    public init(
        id: Int,
        name: String,
        purposes: [Int],
        policyUrl: String?,
        urls: [(langId: String, privacy: String?, legIntClaim: String?)] = [],
        legIntPurposes: [Int] = [],
        specialPurposes: [Int] = [],
        features: [Int] = [],
        specialFeatures: [Int] = [],
        usesCookies: Bool = false,
        cookieMaxAgeSeconds: Int? = nil,
        cookieRefresh: Bool = false,
        usesNonCookieAccess: Bool = false,
        deviceStorageDisclosureUrl: String? = nil,
        stdRetention: Int? = nil,
        purposeRetention: [Int: Int] = [:],
        specialPurposeRetention: [Int: Int] = [:],
        dataDeclaration: [Int] = []
    ) {
        self.id = id
        self.name = name
        self.purposes = purposes
        self.policyUrl = policyUrl
        self.urls = urls
        self.legIntPurposes = legIntPurposes
        self.specialPurposes = specialPurposes
        self.features = features
        self.specialFeatures = specialFeatures
        self.usesCookies = usesCookies
        self.cookieMaxAgeSeconds = cookieMaxAgeSeconds
        self.cookieRefresh = cookieRefresh
        self.usesNonCookieAccess = usesNonCookieAccess
        self.deviceStorageDisclosureUrl = deviceStorageDisclosureUrl
        self.stdRetention = stdRetention
        self.purposeRetention = purposeRetention
        self.specialPurposeRetention = specialPurposeRetention
        self.dataDeclaration = dataDeclaration
    }

    /// Pick a vendor URL for the given language (locale → en → first).
    public func url(_ keyPath: KeyPath<(langId: String, privacy: String?, legIntClaim: String?), String?>,
                    locale: String = "en") -> String? {
        let pick = urls.first { $0.langId == locale } ?? urls.first { $0.langId == "en" } ?? urls.first
        return pick?[keyPath: keyPath]
    }

    public func privacyUrl(locale: String = "en") -> String? { url(\.privacy, locale: locale) ?? policyUrl }
    /// Only meaningful for vendors that actually rely on legitimate interest.
    public func legIntUrl(locale: String = "en") -> String? {
        guard legIntPurposes.contains(where: { liEligiblePurposes.contains($0) }) else { return nil }
        return url(\.legIntClaim, locale: locale)
    }

    /// The layer-2 vendor disclosure — named (never numeric), covering legal
    /// bases, special purposes/features, device storage incl. refresh and
    /// non-cookie access, retention (standard AND per-purpose), data categories,
    /// and the vendor's privacy / legitimate-interest / storage-disclosure links
    /// (TCF v2.2 policy checks #15/#17/#19/#24/#26/#27/#28). Fields the GVL omits
    /// are simply left out.
    public func disclosure(names: GvlNames = GvlNames(), locale: String = "en") -> String {
        func nm(_ ids: [Int], _ map: [Int: String], _ prefix: String) -> String {
            ids.map { map[$0] ?? "\(prefix)\($0)" }.joined(separator: ", ")
        }
        var bits = [String]()
        if !purposes.isEmpty { bits.append("Consent purposes: \(nm(purposes, names.purposes, "Purpose "))") }
        if !legIntPurposes.isEmpty {
            bits.append("Legitimate-interest purposes: \(nm(legIntPurposes, names.purposes, "Purpose "))")
        }
        if !specialPurposes.isEmpty {
            bits.append("Special purposes: \(nm(specialPurposes, names.specialPurposes, "Special purpose "))")
        }
        if !features.isEmpty { bits.append("Features: \(nm(features, names.features, "Feature "))") }
        if !specialFeatures.isEmpty {
            bits.append("Special features: \(nm(specialFeatures, names.specialFeatures, "Special feature "))")
        }

        var storage = [String]()
        if usesCookies {
            if let secs = cookieMaxAgeSeconds, secs > 0 {
                let days = max(1, Int((Double(secs) / 86400).rounded()))
                storage.append("cookies, up to \(days) days" + (cookieRefresh ? ", which may be refreshed" : ""))
            } else {
                storage.append("cookies")
            }
        }
        if usesNonCookieAccess { storage.append("other device storage or access methods") }
        if !storage.isEmpty { bits.append("Device storage: \(storage.joined(separator: "; "))") }

        if let std = stdRetention, std > 0 { bits.append("Data retention: \(std) days") }
        if !purposeRetention.isEmpty {
            let parts = purposeRetention.sorted { $0.key < $1.key }
                .map { "\(names.purposes[$0.key] ?? "Purpose \($0.key)"): \($0.value) days" }
            bits.append("Retention by purpose: \(parts.joined(separator: ", "))")
        }
        if !dataDeclaration.isEmpty {
            bits.append("Data categories: \(nm(dataDeclaration, names.dataCategories, "Category "))")
        }

        if let p = privacyUrl(locale: locale), !p.isEmpty { bits.append("Privacy policy: \(p)") }
        if let li = legIntUrl(locale: locale), !li.isEmpty { bits.append("Legitimate-interest disclosure: \(li)") }
        if let ds = deviceStorageDisclosureUrl, !ds.isEmpty { bits.append("Storage disclosure: \(ds)") }
        return bits.joined(separator: " · ")
    }

    /// Back-compat: the un-named disclosure. Prefer `disclosure(names:locale:)`.
    public var disclosure: String { disclosure() }
}

/// LI-eligible purposes under TCF v2.2 — 1/3/4/5/6 can never carry LI.
public let liEligiblePurposes: Set<Int> = [2, 7, 8, 9, 10, 11]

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

    public func fetchGVL(gvlUrl: String?) async throws -> (version: Int, vendors: [GvlVendor], names: GvlNames) {
        let url = URL(string: (gvlUrl?.isEmpty == false ? gvlUrl! : defaultGvlUrl)) ?? URL(string: defaultGvlUrl)!
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CookiePandaAPIError.decoding
        }
        let version = (raw["vendorListVersion"] as? NSNumber)?.intValue ?? 0
        // id → name maps so the vendor disclosure reads as words (#15/#19/#28).
        // GVL keys are STRINGS; parse them, never cast.
        func field(_ key: String, _ prop: String) -> [Int: String] {
            guard let section = raw[key] as? [String: Any] else { return [:] }
            var out = [Int: String]()
            for (k, v) in section {
                if let id = Int(k), let e = v as? [String: Any], let n = e[prop] as? String { out[id] = n }
            }
            return out
        }
        func nameMap(_ key: String) -> [Int: String] { field(key, "name") }
        func illustrationMap(_ key: String) -> [Int: [String]] {
            guard let section = raw[key] as? [String: Any] else { return [:] }
            var out = [Int: [String]]()
            for (k, v) in section {
                if let id = Int(k), let e = v as? [String: Any],
                   let ill = e["illustrations"] as? [Any] {
                    out[id] = ill.compactMap { $0 as? String }
                }
            }
            return out
        }
        var names = GvlNames()
        names.purposes = nameMap("purposes")
        names.specialPurposes = nameMap("specialPurposes")
        names.features = nameMap("features")
        names.specialFeatures = nameMap("specialFeatures")
        names.dataCategories = nameMap("dataCategories")
        // The standard user-friendly texts (#15) — see GvlNames.purposeDescriptions.
        names.purposeDescriptions = field("purposes", "description")
        names.purposeIllustrations = illustrationMap("purposes")
        names.specialFeatureDescriptions = field("specialFeatures", "description")
        names.specialFeatureIllustrations = illustrationMap("specialFeatures")
        names.stacks = nameMap("stacks")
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
                let ints: ([Any]?) -> [Int] = { ($0)?.compactMap { ($0 as? NSNumber)?.intValue } ?? [] }
                let dr = v["dataRetention"] as? [String: Any]
                let retention = dr?["stdRetention"] as? NSNumber
                // Per-purpose retention: keys are STRINGS in JSON — parse, don't cast.
                func perId(_ key: String) -> [Int: Int] {
                    var out = [Int: Int]()
                    if let pr = dr?[key] as? [String: Any] {
                        for (k, val) in pr {
                            if let pid = Int(k), let days = (val as? NSNumber)?.intValue { out[pid] = days }
                        }
                    }
                    return out
                }
                let perPurpose = perId("purposes")
                // v2.2+ per-language URLs (privacy policy + legitimate-interest claim).
                var urls = [(langId: String, privacy: String?, legIntClaim: String?)]()
                if let raw = v["urls"] as? [[String: Any]] {
                    for u in raw {
                        urls.append((
                            langId: (u["langId"] as? String) ?? "en",
                            privacy: u["privacy"] as? String,
                            legIntClaim: u["legIntClaim"] as? String
                        ))
                    }
                }
                list.append(GvlVendor(
                    id: id,
                    name: name,
                    purposes: purposes,
                    policyUrl: v["policyUrl"] as? String,
                    urls: urls,
                    legIntPurposes: legInt,
                    specialPurposes: ints(v["specialPurposes"] as? [Any]),
                    features: ints(v["features"] as? [Any]),
                    specialFeatures: ints(v["specialFeatures"] as? [Any]),
                    usesCookies: (v["usesCookies"] as? NSNumber)?.boolValue ?? false,
                    cookieMaxAgeSeconds: (v["cookieMaxAgeSeconds"] as? NSNumber)?.intValue,
                    cookieRefresh: (v["cookieRefresh"] as? NSNumber)?.boolValue ?? false,
                    usesNonCookieAccess: (v["usesNonCookieAccess"] as? NSNumber)?.boolValue ?? false,
                    deviceStorageDisclosureUrl: v["deviceStorageDisclosureUrl"] as? String,
                    stdRetention: retention?.intValue,
                    purposeRetention: perPurpose,
                    specialPurposeRetention: perId("specialPurposes"),
                    dataDeclaration: dataDecl
                ))
            }
        }
        list.sort { $0.name.lowercased() < $1.name.lowercased() }
        return (version, list, names)
    }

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
        gppString: String = "",
        gppSid: [Int] = [],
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
        if !gppString.isEmpty { body["gpp_string"] = gppString; body["gpp_sid"] = gppSid }
        if let ua = userAgent { body["user_agent"] = ua }
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        _ = try await session.data(for: req)
    }

    /// Pure (no actor state), so tests can call it directly.
    nonisolated func decodeConfig(from data: Data) throws -> RemoteConfig {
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
            purposesLabel: copy["purposes_label"] as? String ?? BannerConfig().purposesLabel,
            specialFeaturesLabel: copy["special_features_label"] as? String ?? BannerConfig().specialFeaturesLabel,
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
            textDarkColor:       .hex(colors["text_dark"] as? String,       fallback: .init(r: 250, g: 250, b: 250)),
            // Where the TV banner sits and its button corners; unknown → card / pill.
            // The SDK turns bar into panel under TCF (CookiePanda.swift).
            tvLayout: TvLayout(setting: behavior["tv_layout"]),
            buttonShape: ButtonShape(setting: behavior["button_shape"])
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
        let region = (raw["region"] as? String)?.uppercased()
        let jurisdiction = compliance["jurisdiction"] as? String
        // The edge signals jurisdiction two ways: newer configs carry a
        // `compliance.jurisdiction` / `country` block, while the current
        // `/v1/config` responses put `gdpr_applies` + `tcf_enabled` at the
        // top level. Honour both (same fix as the Flutter SDK 0.4.3).
        let tcfApplies = jurisdiction == "gdpr"
            || ((raw["gdpr_applies"] as? Bool) == true && (raw["tcf_enabled"] as? Bool) == true)
            || (country != nil && tcfCountries.contains(country!))

        return RemoteConfig(
            banner: banner,
            translations: translations,
            cmpId: (raw["cmp_id"] as? NSNumber)?.intValue ?? 0,
            cmpVersion: (raw["cmp_version"] as? NSNumber)?.intValue ?? 1,
            vendorListVersion: (raw["vendor_list_version"] as? NSNumber)?.intValue ?? 0,
            country: country,
            region: region,
            tcfApplies: tcfApplies,
            gppSections: GppJurisdiction.sections(
                country: country, region: region, override: jurisdiction,
                forced: ((compliance["gpp_sections"] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }),
            gvlUrl: compliance["gvl_url"] as? String,
            // Top level, NOT under `compliance` — see /v1/config.
            vendorIds: Set(((raw["vendor_ids"] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }),
            liMode: (compliance["tcf_mode"] as? String) == "consent-li",
            tvQr: behavior["tv_qr"] as? Bool ?? true,
            // Top level. Missing or not a boolean → false (standard banner).
            customUIAllowed: raw["custom_ui_allowed"] as? Bool ?? false
        )
    }
}
