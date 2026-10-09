import Foundation

/// First-party storage: our own consent blob + a stable subject id, in
/// `UserDefaults.standard`. The IAB-standard `IABTCF_*` keys are written
/// separately by `IABKeys` (also UserDefaults.standard, unprefixed).
public enum CookiePandaStorage {

    private static let kSubject = "cookiepanda.subject"
    private static let kConsent = "cookiepanda.consent"
    private static let defaults = UserDefaults.standard

    public static func getOrCreateSubjectId() -> String {
        if let existing = defaults.string(forKey: kSubject) { return existing }
        let new = UUID().uuidString.lowercased()
        defaults.set(new, forKey: kSubject)
        return new
    }

    public static func loadConsent() -> ConsentCategories? {
        guard let data = defaults.data(forKey: kConsent) else { return nil }
        return try? JSONDecoder().decode(ConsentCategories.self, from: data)
    }

    public static func save(categories: ConsentCategories) {
        if let data = try? JSONEncoder().encode(categories) {
            defaults.set(data, forKey: kConsent)
        }
    }

    public static func reset() {
        defaults.removeObject(forKey: kConsent)
        IABGPPKeys.clear(from: defaults)
    }
}
