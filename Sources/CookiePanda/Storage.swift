import Foundation

/// Persistent storage backed by UserDefaults.standard so ad SDKs read the
/// IABTCF_* keys at the standard location. Subject id is also persisted so
/// the same anonymous identifier survives app restarts.
public enum CookiePandaStorage {

    private static let kSubject = "cookiepanda.subject"
    private static let kConsent = "cookiepanda.consent"

    // IAB Mobile In-App TCF v2.2 mandated keys.
    private static let kCmpSdkID         = "IABTCF_CmpSdkID"
    private static let kCmpSdkVersion    = "IABTCF_CmpSdkVersion"
    private static let kPolicyVersion    = "IABTCF_PolicyVersion"
    private static let kGdprApplies      = "IABTCF_gdprApplies"
    private static let kTCString         = "IABTCF_TCString"
    private static let kPurposeConsents  = "IABTCF_PurposeConsents"
    // IAB Mobile In-App GPP keys.
    private static let kGppString        = "IABGPP_HDR_GppString"
    private static let kGppSID           = "IABGPP_GppSID"

    private static let defaults = UserDefaults.standard

    public static func getOrCreateSubjectId() -> String {
        if let existing = defaults.string(forKey: kSubject) {
            return existing
        }
        let new = UUID().uuidString.lowercased()
        defaults.set(new, forKey: kSubject)
        return new
    }

    public static func loadConsent() -> ConsentCategories? {
        guard let data = defaults.data(forKey: kConsent) else { return nil }
        return try? JSONDecoder().decode(ConsentCategories.self, from: data)
    }

    public static func save(
        categories: ConsentCategories,
        tcString: String,
        gdprApplies: Bool,
        gppString: String = "",
        gppSid: [Int] = []
    ) {
        if let data = try? JSONEncoder().encode(categories) {
            defaults.set(data, forKey: kConsent)
        }

        // IAB TCF keys
        defaults.set(0, forKey: kCmpSdkID)            // 0 = unregistered; replace when assigned
        defaults.set(1, forKey: kCmpSdkVersion)
        defaults.set(4, forKey: kPolicyVersion)
        defaults.set(gdprApplies ? 1 : 0, forKey: kGdprApplies)
        defaults.set(tcString, forKey: kTCString)
        defaults.set(purposeConsentsBits(for: categories), forKey: kPurposeConsents)

        // IAB GPP keys — only when present.
        if !gppString.isEmpty {
            defaults.set(gppString, forKey: kGppString)
            defaults.set(gppSid.map(String.init).joined(separator: "_"), forKey: kGppSID)
        } else {
            defaults.removeObject(forKey: kGppString)
            defaults.removeObject(forKey: kGppSID)
        }
    }

    public static func reset() {
        defaults.removeObject(forKey: kConsent)
    }

    /// 24-char "1"/"0" string mapping our categories to IAB TCF purposes.
    /// Matches sdks/web/src/tcf/encoder.ts.
    private static func purposeConsentsBits(for c: ConsentCategories) -> String {
        let necessary: Set<Int> = [1]
        let analytics: Set<Int> = [7, 8, 9, 10]
        let advertising: Set<Int> = [2, 3, 4, 5, 6, 11]
        var out = ""
        for purposeId in 1...24 {
            let bit: Bool
            if necessary.contains(purposeId) { bit = c.necessary }
            else if analytics.contains(purposeId) { bit = c.analytics }
            else if advertising.contains(purposeId) { bit = c.advertising }
            else { bit = false }
            out.append(bit ? "1" : "0")
        }
        return out
    }
}
