import SwiftUI

/// TCF v2.2 "layer 2" for tvOS — a focusable, remote-navigable preferences
/// screen: the 11 IAB purposes (name + detail inline), special features
/// (opt-in), and the vendor list. Reached from the banner's "Manage options".
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    /// Push straight to the vendor list on appear — how the layer-1
    /// "See our N vendors" button lands here (TCF v2.2 policy check #6).
    let openVendorList: Bool
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    // TCF v2.2 policy (validator check #21): nothing is pre-ticked. Consent must
    // be an affirmative act, so every purpose / special feature / vendor starts
    // OFF and only "Accept all" turns them all on.
    @State private var purposeOn: Set<Int> = []
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int> = []
    @State private var vendorListActive = false

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        openVendorList: Bool = false,
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.openVendorList = openVendorList
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
    }

    private var primary: Color { config.primaryColor.swiftUIColor }

    public var body: some View {
        NavigationView {
            List {
                Section(header: Text("Purposes")) {
                    ForEach(TCFCatalog.purposes) { p in
                        row(p, set: $purposeOn, counts: vendorCounts(for: p.id))
                    }
                }
                Section(header: Text("Special features (off by default)")) {
                    ForEach(TCFCatalog.specialFeatures) { f in row(f, set: $sfOn) }
                }
                Section {
                    NavigationLink(
                        isActive: $vendorListActive,
                        destination: {
                            VendorListTV(vendors: vendors, selection: $vendorOn, tint: primary)
                        },
                        label: {
                            HStack { Text("Vendors"); Spacer(); Text("\(vendorOn.count)/\(vendors.count)").foregroundColor(.secondary) }
                        }
                    )
                }
                Section {
                    // TCF v2.2 policy checks #18/#22/#23/#26 — we make no
                    // legitimate-interest claims, so we say so explicitly next
                    // to the vendor list rather than leaving it unevidenced.
                    Text(Self.legitimateInterestStatement)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Section {
                    // TCF v2.2: disclose the CMP's own signal storage (#30).
                    Text(Self.storageDisclosure)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Button("Save choices") { onSave(purposeOn, sfOn, vendorOn) }
                    Button("Accept all", action: onAcceptAll)
                    Button("Close", action: onClose)
                }
            }
            .navigationTitle("Privacy preferences")
            .onAppear { if openVendorList { vendorListActive = true } }
        }
        .tint(primary)
    }

    /// TCF v2.2 policy checks #18/#22/#23/#26 — legitimate interest.
    ///
    /// Cookie Panda makes no legitimate-interest claims: every TC string we
    /// emit has empty LI bitfields. A vendor's own GVL entry may still declare
    /// LI purposes (and we show them on the vendor row, per check #17), so the
    /// wording says we do not *act* on them rather than that they don't exist.
    public static let legitimateInterestStatement =
        "No processing here relies on legitimate interest. Every purpose and "
        + "vendor above is requested on the basis of your consent alone, so "
        + "nothing happens unless you switch it on and there is no "
        + "legitimate-interest processing for you to object to. Where a "
        + "vendor's IAB entry lists legitimate-interest purposes we do not act "
        + "on them: we ask for your consent instead and send no "
        + "legitimate-interest signal."

    /// TCF v2.2 policy check #25 — how many disclosed vendors seek consent for a
    /// purpose and how many rely on legitimate interest. Empty until the GVL
    /// lands (never render a bare "0 vendors" while it is still loading).
    private func vendorCounts(for purposeId: Int) -> String {
        guard !vendors.isEmpty else { return "" }
        let consent = vendors.filter { $0.purposes.contains(purposeId) }.count
        let li = vendors.filter { $0.legIntPurposes.contains(purposeId) }.count
        var out = "\(consent) vendor\(consent == 1 ? "" : "s") seek consent"
        if li > 0 { out += ", \(li) rely on legitimate interest" }
        return out
    }

    /// TCF v2.2 policy check #30 — the CMP must disclose its own storage.
    static let storageDisclosure =
        "Cookie Panda stores your consent choices in this device's storage for up to "
        + "12 months (not refreshed without a new choice), so your decision is "
        + "remembered in this app."

    @ViewBuilder
    private func row(_ p: ConsentPurpose, set: Binding<Set<Int>>, counts: String = "") -> some View {
        Toggle(isOn: member(set, p.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(p.name)
                Text(p.detail).font(.caption).foregroundColor(.secondary)
                // Per-purpose legal-basis counts (TCF v2.2 check #25).
                if !counts.isEmpty {
                    Text(counts).font(.caption2).foregroundColor(.secondary)
                }
            }
        }
        .tint(primary)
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
    @Binding var selection: Set<Int>
    let tint: Color

    var body: some View {
        List {
            Section {
                Button("Allow all") { selection = Set(vendors.map(\.id)) }
                Button("Allow none") { selection = [] }
            }
            Section(header: Text("\(vendors.count) IAB-registered vendors")) {
                ForEach(vendors) { v in
                    Toggle(isOn: Binding(
                        get: { selection.contains(v.id) },
                        set: { on in if on { selection.insert(v.id) } else { selection.remove(v.id) } }
                    )) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(v.name)
                            // TCF v2.2 vendor disclosures (#17/#24/#27/#28):
                            // legal bases, device storage duration, retention,
                            // data categories — straight off the GVL entry.
                            let meta = v.disclosure
                            if !meta.isEmpty {
                                Text(meta).font(.caption2).foregroundColor(.secondary)
                            }
                        }
                    }
                    .tint(tint)
                }
            }
        }
        .navigationTitle("Vendors")
    }
}
