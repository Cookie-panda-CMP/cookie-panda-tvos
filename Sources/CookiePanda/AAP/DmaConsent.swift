import Foundation

/// Google DMA / EEA consent signals — the lingua franca every App Attribution
/// Partner (AAP) speaks. Derived once from the visitor's consent and fanned out
/// to whatever partner SDKs are present.
///
/// The four ad/analytics booleans are exactly Google Consent Mode v2's
/// `ad_storage` / `ad_user_data` / `ad_personalization` / `analytics_storage`,
/// so the same record drives web (gtag), Firebase, and every MMP identically.
public struct DmaConsent: Equatable {
    public let gdprApplies: Bool
    public let adStorage: Bool
    public let adUserData: Bool
    public let adPersonalization: Bool
    public let analyticsStorage: Bool
    public let tcString: String
    public let acString: String

    public init(
        gdprApplies: Bool,
        adStorage: Bool,
        adUserData: Bool,
        adPersonalization: Bool,
        analyticsStorage: Bool,
        tcString: String = "",
        acString: String = ""
    ) {
        self.gdprApplies = gdprApplies
        self.adStorage = adStorage
        self.adUserData = adUserData
        self.adPersonalization = adPersonalization
        self.analyticsStorage = analyticsStorage
        self.tcString = tcString
        self.acString = acString
    }

    // TCF purpose ids that gate each Google ad signal under the IAB↔Google DMA
    // mapping: personalisation needs P3+P4; user-data needs P1+P7.
    private static let adUserDataPurposes: Set<Int> = [1, 7]
    private static let adPersonalizationPurposes: Set<Int> = [3, 4]

    /// Build from the high-level categories plus the granular TCF purpose set.
    /// When `purposes` is empty (GPC / category-only paths) the ad signals
    /// collapse to the advertising category — parity with the web Consent Mode
    /// mapping in `sdks/web/src/gcm.ts`.
    public static func from(
        advertising: Bool,
        analytics: Bool,
        purposes: Set<Int>,
        gdprApplies: Bool,
        tcString: String = "",
        acString: String = ""
    ) -> DmaConsent {
        func granular(_ required: Set<Int>) -> Bool {
            advertising && (purposes.isEmpty || required.isSubset(of: purposes))
        }
        return DmaConsent(
            gdprApplies: gdprApplies,
            adStorage: advertising,
            adUserData: granular(adUserDataPurposes),
            adPersonalization: granular(adPersonalizationPurposes),
            analyticsStorage: analytics,
            tcString: tcString,
            acString: acString
        )
    }
}
