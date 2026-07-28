import Foundation

/// Granular TCF v2.2 selection + on-device string building. Mirrors the
/// Flutter SDK's consent engine.
public struct TcfSelection {
    public var purposes: Set<Int>
    public var specialFeatures: Set<Int>
    public var vendors: Set<Int>
    public var acProviders: Set<Int>
    /// LI-eligible purposes the user did NOT object to (opt-out). Empty in
    /// consent-only mode; on reject-all it is empty (objected to everything).
    public var purposeLI: Set<Int>
    /// Vendors whose legitimate interest the user did NOT object to.
    public var vendorLI: Set<Int>

    public init(
        purposes: Set<Int> = [],
        specialFeatures: Set<Int> = [],
        vendors: Set<Int> = [],
        acProviders: Set<Int> = [],
        purposeLI: Set<Int> = [],
        vendorLI: Set<Int> = []
    ) {
        self.purposes = purposes
        self.specialFeatures = specialFeatures
        self.vendors = vendors
        self.acProviders = acProviders
        self.purposeLI = purposeLI
        self.vendorLI = vendorLI
    }

    /// Accept-all: every disclosed purpose / special feature / vendor / partner.
    /// In consent-li mode, LI is opt-out, so accept-all leaves every LI-eligible
    /// purpose and LI-declaring vendor established (`liPurposes` / `liVendors`);
    /// pass empty sets (the default) for consent-only.
    public static func acceptAll(
        allVendors: Set<Int>,
        allAcProviders: Set<Int>,
        allSpecialFeatures: Set<Int> = [1, 2],
        liPurposes: Set<Int> = [],
        liVendors: Set<Int> = []
    ) -> TcfSelection {
        TcfSelection(
            purposes: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
            specialFeatures: allSpecialFeatures,
            vendors: allVendors,
            acProviders: allAcProviders,
            purposeLI: liPurposes,
            vendorLI: liVendors
        )
    }

    /// Reject-all: nothing consented AND every legitimate interest objected to
    /// (all LI bitfields empty) → true parity.
    public static let rejectAll = TcfSelection()

    /// Collapse purposes into the 4 high-level categories.
    public var categories: ConsentCategories {
        func any(_ ids: Set<Int>) -> Bool { !ids.isDisjoint(with: purposes) }
        return ConsentCategories(
            necessary: true,
            analytics: any([7, 8, 9, 10]),
            advertising: any([2, 3, 4, 5, 6, 11]),
            preferences: purposes.contains(1)
        )
    }
}

public struct ConsentStrings {
    public let tcString: String
    public let acString: String
}

/// Today at midnight UTC — TCF v2.2 requires imprecise Created/LastUpdated
/// (a precise timestamp could fingerprint the user; IAB validator check #11).
private func tcfDay() -> Date {
    Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 86_400).rounded(.down) * 86_400)
}

/// Build the TC + AC strings for a selection.
public func buildConsentStrings(
    selection: TcfSelection,
    cmpId: Int,
    cmpVersion: Int,
    consentLanguage: String,
    publisherCountryCode: String,
    vendorListVersion: Int,
    disclosedVendors: Set<Int>? = nil,
    disclosedAc: Set<Int>? = nil,
    created: Date? = nil
) -> ConsentStrings {
    let tc = encodeTcfCore(TcfInput(
        cmpId: cmpId,
        cmpVersion: cmpVersion,
        consentLanguage: consentLanguage,
        publisherCountryCode: publisherCountryCode,
        vendorListVersion: vendorListVersion,
        purposeConsents: selection.purposes,
        purposeLITransparency: selection.purposeLI,
        specialFeatureOptIns: selection.specialFeatures,
        vendorConsents: selection.vendors,
        vendorLI: selection.vendorLI,
        disclosedVendors: disclosedVendors ?? selection.vendors,
        // TCF v2.2 policy: default Created/LastUpdated to the (imprecise)
        // day so a fresh consent can't fingerprint the user.
        created: created ?? tcfDay(),
        lastUpdated: created ?? tcfDay()
    ))
    let ac = encodeAcString(selection.acProviders, disclosedAc ?? selection.acProviders)
    return ConsentStrings(tcString: tc, acString: ac)
}
