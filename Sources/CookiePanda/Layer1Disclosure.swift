import Foundation

/// Builds the first-layer sentence that names the Purposes and Special Features.
///
/// TCF policy check #7 (Appendix B, Policy C(b)(IV) and (V)) requires the first
/// layer to name them **using the standardised names or Stack names from the GVL**.
/// Summarising them in our own words — which is what shipped before Aug 2026 —
/// fails the check; that is precisely why the Roku submission was rejected.
///
/// So the sentence is generated, never translated by hand: the names come from the
/// fetched GVL (``GvlNames``) and fall back to the bundled ``TCFCatalog`` only when
/// the fetch failed. Only the two labels ("Purposes", "Special features") are
/// localised, because only they are our own words.
public enum Layer1Disclosure {

    /// GVL Stack 42 covers exactly purposes 2–11. We disclose purposes 1–11, so
    /// "Purpose 1 + Stack 42" is an exact, lossless restatement of our disclosure —
    /// which is the condition under which a Stack may be shown at all.
    public static let stack42Purposes = Set(2...11)

    /// - Parameters:
    ///   - names: the fetched GVL. When empty, the bundled catalog is used.
    ///   - purposeIds: the purposes actually disclosed. Defaults to 1–11.
    ///   - useStack: collapse purposes 2–11 into Stack 42. Set this on TV/CTV,
    ///     where the ten individual names overflow the notice and truncate —
    ///     a truncated list is a worse #7 failure than the Stack.
    ///   - purposesLabel/specialFeaturesLabel: localised section labels.
    public static func line(
        names: GvlNames,
        purposeIds: [Int] = Array(1...11),
        specialFeatureIds: [Int] = [1, 2],
        useStack: Bool,
        purposesLabel: String,
        specialFeaturesLabel: String
    ) -> String {
        func purposeName(_ id: Int) -> String? {
            names.purposes[id] ?? TCFCatalog.purposes.first { $0.id == id }?.name
        }
        func specialFeatureName(_ id: Int) -> String? {
            names.specialFeatures[id] ?? TCFCatalog.specialFeatures.first { $0.id == id }?.name
        }

        var out = ""
        let ids = purposeIds.sorted()

        // The Stack is only permitted when the purposes it stands for are exactly
        // the ones we disclose — otherwise it would over- or under-state them.
        let stackApplies = useStack && Set(ids).isSuperset(of: stack42Purposes)
        if stackApplies {
            let stackName = names.stacks[42] ?? TCFCatalog.stack42Name
            var parts = ids.filter { !stack42Purposes.contains($0) }.compactMap(purposeName)
            parts.append(stackName)
            out = "\(purposesLabel): " + parts.joined(separator: "; ") + "."
        } else {
            let parts = ids.compactMap(purposeName)
            guard !parts.isEmpty else { return "" }
            out = "\(purposesLabel): " + parts.joined(separator: ", ") + "."
        }

        let sf = specialFeatureIds.sorted().compactMap(specialFeatureName)
        if !sf.isEmpty {
            out += " \(specialFeaturesLabel): " + sf.joined(separator: ", ") + "."
        }
        return out
    }

    /// The same disclosure as ``line(names:purposeIds:specialFeatureIds:useStack:purposesLabel:specialFeaturesLabel:)``,
    /// as list items for the layer-1 purposes box: Purpose 1 + the Stack 42 name when
    /// `useStack` applies (else one item per purpose), and the special-feature names.
    public struct Items: Equatable {
        public let purposes: [String]
        public let specialFeatures: [String]
        public var isEmpty: Bool { purposes.isEmpty && specialFeatures.isEmpty }
    }

    public static func items(
        names: GvlNames,
        purposeIds: [Int] = Array(1...11),
        specialFeatureIds: [Int] = [1, 2],
        useStack: Bool
    ) -> Items {
        func purposeName(_ id: Int) -> String? {
            names.purposes[id] ?? TCFCatalog.purposes.first { $0.id == id }?.name
        }
        func specialFeatureName(_ id: Int) -> String? {
            names.specialFeatures[id] ?? TCFCatalog.specialFeatures.first { $0.id == id }?.name
        }
        let ids = purposeIds.sorted()
        var purposes: [String]
        if useStack && Set(ids).isSuperset(of: stack42Purposes) {
            purposes = ids.filter { !stack42Purposes.contains($0) }.compactMap(purposeName)
            purposes.append(names.stacks[42] ?? TCFCatalog.stack42Name)
        } else {
            purposes = ids.compactMap(purposeName)
        }
        return Items(purposes: purposes, specialFeatures: specialFeatureIds.sorted().compactMap(specialFeatureName))
    }
}
