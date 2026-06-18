import Foundation

/// Writes the IAB-standard `IABTCF_*` keys to `UserDefaults.standard` — where
/// mobile/CTV ad SDKs read consent. `UserDefaults` stores raw (unprefixed) keys
/// natively, so no special handling is needed. Mirrors the web/Flutter writer.
public enum IABKeys {

    /// IAB in-app binary string: char at index n-1 is '1' iff id n is in [set].
    static func bitString(_ set: Set<Int>, _ length: Int) -> String {
        guard length >= 1 else { return "" }
        var s = ""
        s.reserveCapacity(length)
        for i in 1...length { s.append(set.contains(i) ? "1" : "0") }
        return s
    }

    public static func write(
        into defaults: UserDefaults = .standard,
        tcString: String,
        addtlConsent: String,
        gdprApplies: Bool,
        cmpId: Int,
        cmpVersion: Int,
        publisherCC: String,
        purposeConsents: Set<Int>,
        purposeLegitimateInterests: Set<Int> = [],
        specialFeatureOptIns: Set<Int> = [],
        vendorConsents: Set<Int> = [],
        vendorLegitimateInterests: Set<Int> = [],
        purposeOneTreatment: Bool = false,
        useNonStandardStacks: Bool = false
    ) {
        defaults.set(cmpId, forKey: "IABTCF_CmpSdkID")
        defaults.set(cmpVersion, forKey: "IABTCF_CmpSdkVersion")
        defaults.set(4, forKey: "IABTCF_PolicyVersion")
        defaults.set(gdprApplies ? 1 : 0, forKey: "IABTCF_gdprApplies")
        defaults.set(publisherCC, forKey: "IABTCF_PublisherCC")
        defaults.set(purposeOneTreatment ? 1 : 0, forKey: "IABTCF_PurposeOneTreatment")
        defaults.set(useNonStandardStacks ? 1 : 0, forKey: "IABTCF_UseNonStandardStacks")
        defaults.set(tcString, forKey: "IABTCF_TCString")
        defaults.set(addtlConsent, forKey: "IABTCF_AddtlConsent")
        defaults.set(bitString(purposeConsents, 24), forKey: "IABTCF_PurposeConsents")
        defaults.set(bitString(purposeLegitimateInterests, 24), forKey: "IABTCF_PurposeLegitimateInterests")
        defaults.set(bitString(specialFeatureOptIns, 12), forKey: "IABTCF_SpecialFeaturesOptIns")
        defaults.set(bitString(vendorConsents, vendorConsents.max() ?? 0), forKey: "IABTCF_VendorConsents")
        defaults.set(bitString(vendorLegitimateInterests, vendorLegitimateInterests.max() ?? 0), forKey: "IABTCF_VendorLegitimateInterests")
    }
}
