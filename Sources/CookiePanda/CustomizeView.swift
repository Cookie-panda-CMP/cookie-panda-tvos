import SwiftUI

/// TCF v2.2 "layer 2" for tvOS — a focusable, remote-navigable preferences
/// screen: the 11 IAB purposes (name + detail + illustrations inline), special
/// features (opt-in), and the vendor list. In consent-li mode every LI-eligible
/// purpose and LI-declaring vendor also gets an OBJECT toggle (opt-out).
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    /// GVL id→name maps for the per-vendor disclosure (#15/#19/#28).
    var names: GvlNames = GvlNames()
    /// consent-li mode: render the legitimate-interest OBJECT controls.
    let withLI: Bool
    /// Push straight to the vendor list on appear — how the layer-1
    /// "See our N vendors" button lands here (TCF v2.2 policy check #6).
    let openVendorList: Bool
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>,
                 _ purposeLI: Set<Int>, _ vendorLI: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    // TCF v2.2 policy (validator check #21): nothing is pre-ticked for consent.
    // Legitimate interest is the inverse (opt-out): established until objected.
    @State private var purposeOn: Set<Int> = []
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int> = []
    @State private var purposeLIOn: Set<Int> = []
    @State private var vendorLIOn: Set<Int> = []
    @State private var vendorListActive = false
    @State private var liPrimed = false

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        names: GvlNames = GvlNames(),
        withLI: Bool = false,
        openVendorList: Bool = false,
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.names = names
        self.withLI = withLI
        self.openVendorList = openVendorList
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
    }

    private var primary: Color { config.primaryColor.swiftUIColor }

    private var liPurposes: Set<Int> {
        guard withLI else { return [] }
        return Set(TCFCatalog.liEligiblePurposes.filter { id in
            vendors.contains { $0.legIntPurposes.contains(id) }
        })
    }
    private var liVendors: Set<Int> {
        guard withLI else { return [] }
        return Set(vendors.filter { !$0.legIntPurposes.filter(TCFCatalog.liEligiblePurposes.contains).isEmpty }.map(\.id))
    }

    public var body: some View {
        NavigationView {
            List {
                if withLI {
                    Section {
                        Text(Self.legitimateInterestNote).font(.caption).foregroundColor(.secondary)
                        Button("Object to all legitimate interest") { purposeLIOn = []; vendorLIOn = [] }
                        Button("Allow all legitimate interest") { purposeLIOn = liPurposes; vendorLIOn = liVendors }
                    }
                }
                Section(header: Text("Purposes")) {
                    ForEach(TCFCatalog.purposes) { p in
                        row(p, set: $purposeOn, counts: vendorCounts(for: p.id), liEligible: liPurposes.contains(p.id))
                    }
                }
                Section(header: Text("Special features (off by default)")) {
                    ForEach(TCFCatalog.specialFeatures) { f in row(f, set: $sfOn, liEligible: false, isSpecialFeature: true) }
                }
                Section {
                    NavigationLink(
                        isActive: $vendorListActive,
                        destination: {
                            VendorListTV(vendors: vendors, names: names, selection: $vendorOn,
                                         withLI: withLI, liSelection: $vendorLIOn,
                                         liVendorIds: liVendors, tint: primary)
                        },
                        label: {
                            HStack { Text("Vendors"); Spacer(); Text("\(vendorOn.count)/\(vendors.count)").foregroundColor(.secondary) }
                        }
                    )
                }
                if !withLI {
                    Section {
                        // Consent-only: no LI claimed, stated explicitly (#18/#22/#23/#26).
                        Text(Self.consentOnlyStatement).font(.caption).foregroundColor(.secondary)
                    }
                }
                Section {
                    // TCF v2.2: disclose the CMP's own signal storage, named (#30).
                    Text(Self.storageDisclosure).font(.caption).foregroundColor(.secondary)
                    Button("Save choices") { onSave(purposeOn, sfOn, vendorOn, purposeLIOn, vendorLIOn) }
                    Button("Accept all", action: onAcceptAll)
                    Button("Close", action: onClose)
                }
            }
            .navigationTitle("Privacy preferences")
            .onAppear {
                if openVendorList { vendorListActive = true }
                if withLI && !liPrimed {  // LI opt-out: seed everything established
                    purposeLIOn = liPurposes
                    vendorLIOn = liVendors
                    liPrimed = true
                }
            }
        }
        // Opaque backdrop: the sheet inherits a clear background when the SDK
        // is hosted in a transparent overlay window (UIKit apps), which let
        // the layer-1 banner bleed through the preferences screen.
        .background(config.backgroundDarkColor.swiftUIColor.ignoresSafeArea())
        .tint(primary)
    }

    /// consent-li transparency note (validator checks #18/#22/#23/#26).
    static let legitimateInterestNote =
        "Some vendors process a limited set of your data under legitimate "
        + "interest instead of asking for consent — permitted only for "
        + "measurement, audience insight and service-improvement purposes. It is "
        + "active by default; use the legitimate-interest toggles to object."

    /// Shown only in consent-only mode (no LI claimed at all).
    public static let consentOnlyStatement =
        "No processing here relies on legitimate interest. Every purpose and "
        + "vendor above is requested on the basis of your consent alone, so "
        + "nothing happens unless you switch it on and there is no "
        + "legitimate-interest processing for you to object to."

    /// TCF v2.2 policy check #25 — legal-basis counts per purpose.
    private func vendorCounts(for purposeId: Int) -> String {
        guard !vendors.isEmpty else { return "" }
        let consent = vendors.filter { $0.purposes.contains(purposeId) }.count
        let li = vendors.filter { $0.legIntPurposes.contains(purposeId) }.count
        var out = "\(consent) vendor\(consent == 1 ? "" : "s") seek consent"
        if li > 0 { out += ", \(li) rely on legitimate interest" }
        return out
    }

    /// TCF v2.2 policy check #30 — the CMP must disclose its own storage, named.
    static let storageDisclosure =
        "Cookie Panda stores your consent in this app's storage under the "
        + "standard IAB TCF keys (IABTCF_TCString, IABTCF_gdprApplies and the "
        + "other IABTCF_* entries) for up to 12 months, so your decision is "
        + "remembered on this device."

    @ViewBuilder
    private func row(_ p: ConsentPurpose, set: Binding<Set<Int>>, counts: String = "",
                     liEligible: Bool, isSpecialFeature: Bool = false) -> some View {
        // Policy Appendix B(b) / check #15 wants the STANDARD text. The GVL is the
        // only authoritative copy, so prefer what we fetched and treat the bundled
        // catalog as the offline fallback — bundling alone is how Special Feature 2's
        // name went stale when GVL v172 renamed it.
        let liveName = (isSpecialFeature ? names.specialFeatures[p.id] : names.purposes[p.id]) ?? p.name
        let liveDetail = (isSpecialFeature ? names.specialFeatureDescriptions[p.id] : names.purposeDescriptions[p.id]) ?? p.detail
        let liveIllustrations = (isSpecialFeature ? names.specialFeatureIllustrations[p.id] : names.purposeIllustrations[p.id]) ?? p.illustrations
        return Toggle(isOn: member(set, p.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(liveName)
                Text(liveDetail).font(.caption).foregroundColor(.secondary)
                // TCF v2.2 policy check #15 — standard illustrations.
                ForEach(Array(liveIllustrations.enumerated()), id: \.offset) { _, ex in
                    Text("• " + ex).font(.caption2).foregroundColor(.secondary)
                }
                // Per-purpose legal-basis counts (TCF v2.2 check #25).
                if !counts.isEmpty {
                    Text(counts).font(.caption2).foregroundColor(.secondary)
                }
            }
        }
        .tint(primary)
        if liEligible {
            // The legitimate-interest OBJECT control (opt-out, on until objected).
            Toggle(isOn: member($purposeLIOn, p.id)) {
                Text("↳ Legitimate interest — on unless you object").font(.caption).foregroundColor(.secondary)
            }
            .tint(primary)
        }
    }

    private func member(_ set: Binding<Set<Int>>, _ id: Int) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(id) },
            set: { on in if on { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) } }
        )
    }
}

struct VendorListTV: View {
    let vendors: [GvlVendor]
    var names: GvlNames = GvlNames()
    @Binding var selection: Set<Int>
    let withLI: Bool
    @Binding var liSelection: Set<Int>
    let liVendorIds: Set<Int>
    let tint: Color

    var body: some View {
        List {
            Section {
                Button("Allow all") { selection = Set(vendors.map(\.id)) }
                Button("Allow none") { selection = [] }
                if withLI {
                    Button("Object to all legitimate interest") { liSelection = [] }
                    Button("Allow all legitimate interest") { liSelection = liVendorIds }
                }
            }
            Section(header: Text("\(vendors.count) IAB-registered vendors")) {
                ForEach(vendors) { v in
                    Toggle(isOn: member($selection, v.id)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(v.name)
                            // TCF v2.2 vendor disclosures (#17/#24/#27/#28).
                            let meta = v.disclosure(names: names)
                            if !meta.isEmpty {
                                Text(meta).font(.caption2).foregroundColor(.secondary)
                            }
                        }
                    }
                    .tint(tint)
                    if withLI && liVendorIds.contains(v.id) {
                        Toggle(isOn: member($liSelection, v.id)) {
                            Text("↳ Legitimate interest — on unless you object").font(.caption).foregroundColor(.secondary)
                        }
                        .tint(tint)
                    }
                }
            }
        }
        .navigationTitle("Vendors")
    }

    private func member(_ set: Binding<Set<Int>>, _ id: Int) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(id) },
            set: { on in if on { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) } }
        )
    }
}
