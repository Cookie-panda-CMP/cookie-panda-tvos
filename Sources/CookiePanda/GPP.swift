import Foundation

// IAB GPP v1.1 — header, US sections, jurisdiction → sections, and the
// `IABGPP_*` in-app keys. A 1:1 port of the web SDK (sdks/web/src/gpp/), tested
// against the shared IAB-generated vectors in sdks/gpp-test-vectors.json.
// Keep this file identical between the iOS and tvOS packages.

public enum GppEncoder {

    // MARK: Header

    /// Fibonacci coding: Zeckendorf bits from F(2)=1 upward, then a terminating 1.
    static func writeFibonacci(_ w: inout BitWriter, _ n: Int) {
        var fibs = [1, 2]
        while fibs[fibs.count - 1] <= n { fibs.append(fibs[fibs.count - 1] + fibs[fibs.count - 2]) }
        var used = [Bool](repeating: false, count: fibs.count)
        var rem = n
        var top = 0
        for i in stride(from: fibs.count - 1, through: 0, by: -1) where fibs[i] <= rem {
            used[i] = true
            rem -= fibs[i]
            top = max(top, i)
        }
        for i in 0...top { w.writeBool(used[i]) }
        w.writeBool(true)
    }

    /// Type 3, Version 1, then the section ids as a Fibonacci range: 12-bit
    /// NumEntries, and per entry IsARange = 0 + the offset from the previous id.
    public static func encodeHeader(_ sectionIds: [Int]) -> String {
        let ids = Array(Set(sectionIds)).sorted()
        var w = BitWriter()
        w.writeInt(3, 6)
        w.writeInt(1, 6)
        w.writeInt(ids.count, 12)
        var prev = 0
        for id in ids {
            w.writeBool(false)
            writeFibonacci(&w, id - prev)
            prev = id
        }
        return base64UrlEncode(w.toBytes())
    }

    // MARK: US sections

    /// 0 = not applicable, 1 = yes (opted out / no consent), 2 = no.
    public struct StateConsent: Equatable {
        public var saleOptOut: Int
        public var sharingOptOut: Int
        public var targetedAdsOptOut: Int
        public var sensitiveDataOptOut: Int
        public var knownChild: Bool

        /// Same rule as web `stateConsentFromCategories`.
        public static func from(advertising: Bool, analytics: Bool, gpc: Bool, knownChild: Bool) -> StateConsent {
            let adsRejected = !advertising || gpc
            let out = adsRejected ? 1 : 2
            return StateConsent(saleOptOut: out, sharingOptOut: out, targetedAdsOptOut: out,
                                sensitiveDataOptOut: adsRejected && !analytics ? 1 : 2, knownChild: knownChild)
        }
    }

    /// (field name, element count); every field is 2 bits per element.
    typealias Field = (String, Int)

    struct Layout { let version: Int; let gpc: Bool; let core: [Field] }

    private static let mspa: [Field] = [("MspaCoveredTransaction", 1), ("MspaOptOutOptionMode", 1), ("MspaServiceProviderMode", 1)]

    private static func processing(_ sensitive: Int, _ child: Int) -> [Field] {
        [("ProcessingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1), ("SaleOptOut", 1),
         ("TargetedAdvertisingOptOut", 1), ("SensitiveDataProcessing", sensitive), ("KnownChildSensitiveDataConsents", child),
         ("AdditionalDataProcessingConsent", 1)] + mspa
    }

    /// Core-segment layouts from the IAB GPP US-section specs (ids 7–22).
    static let sections: [Int: Layout] = [
        7: Layout(version: 2, gpc: true, core: [
            ("SharingNotice", 1), ("SaleOptOutNotice", 1), ("SharingOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1),
            ("SensitiveDataProcessingOptOutNotice", 1), ("SensitiveDataLimitUseNotice", 1), ("SaleOptOut", 1), ("SharingOptOut", 1),
            ("TargetedAdvertisingOptOut", 1), ("SensitiveDataProcessing", 16), ("KnownChildSensitiveDataConsents", 3),
            ("PersonalDataConsents", 1)] + mspa),
        8: Layout(version: 1, gpc: true, core: [
            ("SaleOptOutNotice", 1), ("SharingOptOutNotice", 1), ("SensitiveDataLimitUseNotice", 1), ("SaleOptOut", 1),
            ("SharingOptOut", 1), ("SensitiveDataProcessing", 9), ("KnownChildSensitiveDataConsents", 2),
            ("PersonalDataConsents", 1)] + mspa),
        9: Layout(version: 1, gpc: false, core: [
            ("SharingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1), ("SaleOptOut", 1),
            ("TargetedAdvertisingOptOut", 1), ("SensitiveDataProcessing", 8), ("KnownChildSensitiveDataConsents", 1)] + mspa),
        10: Layout(version: 1, gpc: true, core: [
            ("SharingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1), ("SaleOptOut", 1),
            ("TargetedAdvertisingOptOut", 1), ("SensitiveDataProcessing", 7), ("KnownChildSensitiveDataConsents", 1)] + mspa),
        11: Layout(version: 1, gpc: false, core: [
            ("SharingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1),
            ("SensitiveDataProcessingOptOutNotice", 1), ("SaleOptOut", 1), ("TargetedAdvertisingOptOut", 1),
            ("SensitiveDataProcessing", 8), ("KnownChildSensitiveDataConsents", 1)] + mspa),
        12: Layout(version: 1, gpc: true, core: [
            ("SharingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1), ("SaleOptOut", 1),
            ("TargetedAdvertisingOptOut", 1), ("SensitiveDataProcessing", 8), ("KnownChildSensitiveDataConsents", 3)] + mspa),
        13: Layout(version: 1, gpc: false, core: processing(8, 3)),
        14: Layout(version: 1, gpc: true, core: [
            ("SharingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1), ("SaleOptOut", 1),
            ("TargetedAdvertisingOptOut", 1), ("SensitiveDataProcessing", 8), ("KnownChildSensitiveDataConsents", 3),
            ("AdditionalDataProcessingConsent", 1)] + mspa),
        15: Layout(version: 1, gpc: true, core: processing(11, 3)),
        16: Layout(version: 1, gpc: true, core: processing(8, 1)),
        17: Layout(version: 1, gpc: true, core: processing(9, 5)),
        18: Layout(version: 1, gpc: true, core: [
            ("ProcessingNotice", 1), ("SaleOptOutNotice", 1), ("TargetedAdvertisingOptOutNotice", 1),
            ("SensitiveDataOptOutNotice", 1), ("SaleOptOut", 1), ("TargetedAdvertisingOptOut", 1),
            ("SensitiveDataProcessing", 8), ("KnownChildSensitiveDataConsents", 1)] + mspa),
        19: Layout(version: 1, gpc: true, core: processing(8, 1)),
        20: Layout(version: 1, gpc: true, core: processing(8, 3)),
        21: Layout(version: 1, gpc: true, core: processing(10, 5)),
        22: Layout(version: 1, gpc: true, core: processing(8, 1)),
    ]

    /// The value written for one element of a field. Same mapping as web `fieldValue`.
    static func fieldValue(_ field: String, _ c: StateConsent) -> Int {
        switch field {
        case "SharingNotice", "ProcessingNotice", "SaleOptOutNotice", "SharingOptOutNotice",
             "TargetedAdvertisingOptOutNotice", "SensitiveDataProcessingOptOutNotice",
             "SensitiveDataOptOutNotice", "SensitiveDataLimitUseNotice":
            return 1
        case "SaleOptOut": return c.saleOptOut
        case "SharingOptOut": return c.sharingOptOut
        case "TargetedAdvertisingOptOut": return c.targetedAdsOptOut
        case "SensitiveDataProcessing": return c.sensitiveDataOptOut
        case "KnownChildSensitiveDataConsents": return c.knownChild ? 1 : 0
        case "MspaCoveredTransaction": return 1
        case "MspaOptOutOptionMode": return 1
        case "MspaServiceProviderMode": return 2
        default: return 0
        }
    }

    /// One US section: the core segment, plus ".<gpc segment>" where the spec defines one.
    public static func encodeSection(_ id: Int, _ c: StateConsent, gpc: Bool) -> String {
        guard let layout = sections[id] else { return "" }
        var w = BitWriter()
        w.writeInt(layout.version, 6)
        for (name, count) in layout.core {
            let v = fieldValue(name, c)
            for _ in 0..<count { w.writeInt(v, 2) }
        }
        let core = base64UrlEncode(w.toBytes())
        guard layout.gpc else { return core }
        var g = BitWriter()
        g.writeInt(1, 2)
        g.writeBool(gpc)
        return core + "." + base64UrlEncode(g.toBytes())
    }

    // MARK: Full string

    public struct Output: Equatable {
        public let gppString: String
        public let sectionIds: [Int]
        /// Encoded payload per section id, for the `IABGPP_<id>_String` keys.
        public let payloads: [Int: String]
    }

    /// Same as web `buildGppString`. Section 2 carries `tcString` unchanged.
    public static func build(sections wanted: [Int], advertising: Bool, analytics: Bool,
                             gpc: Bool = false, knownChild: Bool = false, tcString: String?) -> Output {
        var ids = wanted
        if let tc = tcString, !tc.isEmpty, !ids.contains(2) { ids.append(2) }
        ids = Array(Set(ids)).sorted().filter { $0 == 2 ? !(tcString ?? "").isEmpty : sections[$0] != nil }
        guard !ids.isEmpty else { return Output(gppString: "", sectionIds: [], payloads: [:]) }
        let consent = StateConsent.from(advertising: advertising, analytics: analytics, gpc: gpc, knownChild: knownChild)
        var payloads: [Int: String] = [:]
        for id in ids { payloads[id] = id == 2 ? tcString! : encodeSection(id, consent, gpc: gpc) }
        let s = ([encodeHeader(ids)] + ids.map { payloads[$0]! }).joined(separator: "~")
        return Output(gppString: s, sectionIds: ids, payloads: payloads)
    }
}

/// Which GPP sections apply to a visitor. Same rule as web `resolveJurisdiction`.
public enum GppJurisdiction {
    static let gdprCountries: Set<String> = [
        "AT", "BE", "BG", "CY", "CZ", "DE", "DK", "EE", "ES", "FI", "FR", "GB", "GR",
        "HR", "HU", "IE", "IS", "IT", "LI", "LT", "LU", "LV", "MT", "NL", "NO", "PL",
        "PT", "RO", "SE", "SI", "SK", "CH", "UK",
    ]
    static let stateSections: [String: Int] = [
        "CA": 8, "VA": 9, "CO": 10, "UT": 11, "CT": 12, "MT": 14, "OR": 15, "TX": 16,
        "DE": 17, "IA": 18, "NE": 19, "NH": 20, "NJ": 21, "TN": 22,
    ]
    /// Framework override (compliance.jurisdiction) → sections.
    static let frameworkSections: [String: [Int]] = [
        "gdpr": [2], "usnat": [7], "ccpa": [7, 8], "vcdpa": [7, 9], "cpa": [7, 10], "ctdpa": [7, 12],
        "ucpa": [7, 11], "tdpsa": [7, 16], "mtcdpa": [7, 14], "ocpa": [7, 15], "tipa": [7, 22],
        "ddpa": [7, 17], "idpa": [7, 18], "nhpa": [7, 20], "njdpa": [7, 21],
    ]

    /// - Parameter forced: the workspace's `compliance.gpp_sections` override (wins when non-empty).
    public static func sections(country: String?, region: String?, override: String?, forced: [Int] = []) -> [Int] {
        if !forced.isEmpty { return forced }
        if let o = override, !o.isEmpty { return frameworkSections[o] ?? [] }
        let cc = (country ?? "").uppercased()
        if gdprCountries.contains(cc) { return [2] }
        if cc == "US" {
            if let s = stateSections[(region ?? "").uppercased()] { return [7, s] }
            return [7]
        }
        return []
    }
}

/// Writes / clears the IAB GPP in-app keys in `UserDefaults.standard`.
public enum IABGPPKeys {
    public static func write(into defaults: UserDefaults = .standard, _ out: GppEncoder.Output, applicable: [Int]) {
        clear(from: defaults)
        guard !out.gppString.isEmpty else { return }
        defaults.set(1, forKey: "IABGPP_HDR_Version")
        defaults.set(out.sectionIds.map(String.init).joined(separator: "_"), forKey: "IABGPP_HDR_Sections")
        defaults.set(out.gppString, forKey: "IABGPP_HDR_GppString")
        defaults.set(applicable.sorted().map(String.init).joined(separator: "_"), forKey: "IABGPP_GppSID")
        for (id, payload) in out.payloads { defaults.set(payload, forKey: "IABGPP_\(id)_String") }
    }

    /// Removes every `IABGPP_*` key, so no stale string outlives a reset or a move out of scope.
    public static func clear(from defaults: UserDefaults = .standard) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("IABGPP_") {
            defaults.removeObject(forKey: key)
        }
    }
}

/// The ad-request privacy params, same names as the web SDK's `getAdParams()`.
public struct CookiePandaAdParams: Equatable, Sendable {
    /// 1 when TCF applies, else 0.
    public let gdpr: Int
    public let gdprConsent: String
    public let addtlConsent: String
    public let gpp: String
    public let gppSid: [Int]
}

extension CookiePandaSDK {
    /// Current consent signals for ad requests, read from the IAB keys the SDK
    /// wrote on the last decision. Empty strings / [] before any decision.
    public static func getAdParams(from defaults: UserDefaults = .standard) -> CookiePandaAdParams {
        let gdpr = defaults.integer(forKey: "IABTCF_gdprApplies")
        let sid = (defaults.string(forKey: "IABGPP_GppSID") ?? "").split(separator: "_").compactMap { Int($0) }
        return CookiePandaAdParams(
            gdpr: gdpr,
            gdprConsent: gdpr == 1 ? (defaults.string(forKey: "IABTCF_TCString") ?? "") : "",
            addtlConsent: gdpr == 1 ? (defaults.string(forKey: "IABTCF_AddtlConsent") ?? "") : "",
            gpp: defaults.string(forKey: "IABGPP_HDR_GppString") ?? "",
            gppSid: sid
        )
    }
}
