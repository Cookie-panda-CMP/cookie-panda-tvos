import SwiftUI

/// TCF v2.2 "layer 2" for tvOS — a focusable, remote-navigable preferences
/// screen: the 11 IAB purposes (name + detail inline), special features
/// (opt-in), and the vendor list. Reached from the banner's "Manage options".
public struct CustomizeView: View {
    let config: BannerConfig
    let vendors: [GvlVendor]
    let onSave: (_ purposes: Set<Int>, _ specialFeatures: Set<Int>, _ vendors: Set<Int>) -> Void
    let onAcceptAll: () -> Void
    let onClose: () -> Void

    @State private var purposeOn: Set<Int>
    @State private var sfOn: Set<Int> = []
    @State private var vendorOn: Set<Int>

    public init(
        config: BannerConfig,
        vendors: [GvlVendor],
        onSave: @escaping (Set<Int>, Set<Int>, Set<Int>) -> Void,
        onAcceptAll: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.config = config
        self.vendors = vendors
        self.onSave = onSave
        self.onAcceptAll = onAcceptAll
        self.onClose = onClose
        _purposeOn = State(initialValue: Set(TCFCatalog.purposes.map(\.id)))
        _vendorOn = State(initialValue: Set(vendors.map(\.id)))
    }

    private var primary: Color { config.primaryColor.swiftUIColor }

    public var body: some View {
        NavigationView {
            List {
                Section(header: Text("Purposes")) {
                    ForEach(TCFCatalog.purposes) { p in row(p, set: $purposeOn) }
                }
                Section(header: Text("Special features (off by default)")) {
                    ForEach(TCFCatalog.specialFeatures) { f in row(f, set: $sfOn) }
                }
                Section {
                    NavigationLink {
                        VendorListTV(vendors: vendors, selection: $vendorOn, tint: primary)
                    } label: {
                        HStack { Text("Vendors"); Spacer(); Text("\(vendorOn.count)/\(vendors.count)").foregroundColor(.secondary) }
                    }
                }
                Section {
                    Button("Save choices") { onSave(purposeOn, sfOn, vendorOn) }
                    Button("Accept all", action: onAcceptAll)
                    Button("Close", action: onClose)
                }
            }
            .navigationTitle("Privacy preferences")
        }
        .tint(primary)
    }

    @ViewBuilder
    private func row(_ p: ConsentPurpose, set: Binding<Set<Int>>) -> some View {
        Toggle(isOn: member(set, p.id)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(p.name)
                Text(p.detail).font(.caption).foregroundColor(.secondary)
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
                        Text(v.name)
                    }
                    .tint(tint)
                }
            }
        }
        .navigationTitle("Vendors")
    }
}
