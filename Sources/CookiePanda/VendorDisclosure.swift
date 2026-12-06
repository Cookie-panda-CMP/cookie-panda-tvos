import Foundation
import SwiftUI
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

// MARK: - formatting (the same rules on every SDK)

/// The words the vendor list and the vendor details page use. Pure functions,
/// so the tests can pin them; every SDK formats the same way.
public enum VendorFormat {
    /// Whole days from seconds: `round(s / 86400)`, at least 1.
    public static func days(fromSeconds s: Int) -> Int {
        max(1, Int((Double(s) / 86400).rounded()))
    }

    /// `d >= 60` → "13 months", else "45 days" ("1 day").
    public static func duration(days d: Int) -> String {
        if d >= 60 { return "\(Int((Double(d) / 30.4).rounded())) months" }
        return count(d, "day", "days")
    }

    /// "1 purpose", "7 purposes".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }

    /// The row's second line: "7 purposes  ·  4 on legitimate interest  ·
    /// cookies up to 13 months  ·  keeps data 13 months".
    public static func summary(_ v: GvlVendor) -> String {
        var parts = [String]()
        parts.append(v.purposes.isEmpty ? "No consent purposes" : count(v.purposes.count, "purpose", "purposes"))
        if !v.legIntPurposes.isEmpty { parts.append("\(v.legIntPurposes.count) on legitimate interest") }
        if !v.usesCookies {
            parts.append("no cookies")
        } else if let s = v.cookieMaxAgeSeconds, s > 0 {
            parts.append("cookies up to \(duration(days: days(fromSeconds: s)))")
        } else {
            parts.append("session cookies")
        }
        if let r = v.stdRetention, r > 0 { parts.append("keeps data \(duration(days: r))") }
        return parts.joined(separator: "  ·  ")
    }

    /// The details header: "IAB TCF vendor 91 · 7 purposes · 2 special purposes
    /// · 3 features" (zero parts left out, except the purposes).
    public static func subline(_ v: GvlVendor) -> String {
        var parts = ["IAB TCF vendor \(v.id)", count(v.purposes.count, "purpose", "purposes")]
        if !v.specialPurposes.isEmpty { parts.append(count(v.specialPurposes.count, "special purpose", "special purposes")) }
        if !v.features.isEmpty { parts.append(count(v.features.count, "feature", "features")) }
        return parts.joined(separator: " · ")
    }

    /// Up to two initials from the letters of the name: "Criteo SA" → "CS".
    public static func initials(_ name: String) -> String {
        let words = String(name.filter { $0.isLetter || $0 == " " }).split(separator: " ")
        let out = String(words.prefix(2).compactMap(\.first)).uppercased()
        return out.isEmpty ? String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased() : out
    }

    /// "Consent for the 7 purposes below".
    public static func consentLine(_ v: GvlVendor) -> String {
        switch v.purposes.count {
        case 0: return "No purposes ask for consent"
        case 1: return "Consent for the 1 purpose below"
        default: return "Consent for the \(v.purposes.count) purposes below"
        }
    }

    /// A URL as the viewer types it: no scheme, no trailing slash.
    public static func hostPath(_ url: String) -> String {
        var s = url
        for scheme in ["https://", "http://"] where s.lowercased().hasPrefix(scheme) {
            s = String(s.dropFirst(scheme.count))
        }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    // Storage table cells.

    /// "Cookie" / "Web storage" / "App storage" / any other value capitalized.
    public static func storageType(_ raw: String) -> String {
        switch raw.lowercased() {
        case "cookie": return "Cookie"
        case "web": return "Web storage"
        case "app": return "App storage"
        case "": return "—"
        default: return raw.prefix(1).uppercased() + raw.dropFirst()
        }
    }

    /// 0, missing or negative = "Session".
    public static func expires(_ maxAgeSeconds: Int?) -> String {
        guard let s = maxAgeSeconds, s > 0 else { return "Session" }
        return duration(days: days(fromSeconds: s))
    }

    public static func usedFor(_ item: VendorStorageItem) -> String {
        if item.optOut { return "Remembers your opt-out" }
        if !item.purposes.isEmpty {
            return (item.purposes.count == 1 ? "Purpose " : "Purposes ")
                + item.purposes.map(String.init).joined(separator: ", ")
        }
        if let d = item.description?.trimmingCharacters(in: .whitespacesAndNewlines), !d.isEmpty { return d }
        return "—"
    }
}

// MARK: - device storage disclosure

/// One entry of a vendor's device storage disclosure (IAB
/// `deviceStorageDisclosureUrl` JSON, or the edge's copy of it).
public struct VendorStorageItem: Equatable, Sendable {
    public var identifier: String
    public var type: String
    public var maxAgeSeconds: Int?
    public var cookieRefresh: Bool
    public var domains: [String]
    public var purposes: [Int]
    public var specialPurposes: [Int]
    public var description: String?
    public var optOut: Bool
}

public enum VendorStorageState: Equatable, Sendable {
    case loading
    case loaded([VendorStorageItem])
    case empty
    case failed
}

/// Loads a vendor's device storage list lazily, when its details page opens:
/// 1. the edge's copy, `GET {apiBaseUrl}/v1/vendor-storage/{id}.js` (JSON body);
/// 2. if that fails, the vendor's `deviceStorageDisclosureUrl` directly (https
///    only, 8 s, at most 512 KB — a native app has no CORS to worry about);
/// 3. if both fail: `.failed` (the page shows the URL as a QR code).
/// Results are cached per vendor for the session; failures are retried the
/// next time the page opens.
public enum VendorStorage {
    static let timeout: TimeInterval = 8
    static let maxBytes = 512 * 1024

    @MainActor private static var cache: [Int: VendorStorageState] = [:]

    @MainActor public static func cached(_ vendorId: Int) -> VendorStorageState? { cache[vendorId] }

    /// Parses `{"disclosures":[…]}`; nil when the body is not that shape.
    public static func parse(_ data: Data) -> [VendorStorageItem]? {
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = raw["disclosures"] as? [Any] else { return nil }
        func ints(_ v: Any?) -> [Int] { ((v as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue } }
        return list.compactMap { e -> VendorStorageItem? in
            guard let d = e as? [String: Any] else { return nil }
            var domains = [String]()
            if let one = d["domain"] as? String, !one.isEmpty { domains.append(one) }
            for x in (d["domains"] as? [Any]) ?? [] { if let s = x as? String, !s.isEmpty, !domains.contains(s) { domains.append(s) } }
            return VendorStorageItem(
                identifier: (d["identifier"] as? String) ?? "—",
                type: (d["type"] as? String) ?? "",
                maxAgeSeconds: (d["maxAgeSeconds"] as? NSNumber)?.intValue,
                cookieRefresh: (d["cookieRefresh"] as? NSNumber)?.boolValue ?? false,
                domains: domains,
                purposes: ints(d["purposes"]),
                specialPurposes: ints(d["specialPurposes"]),
                description: d["description"] as? String,
                optOut: (d["optOut"] as? NSNumber)?.boolValue ?? false
            )
        }
    }

    static func edgeURL(apiBaseUrl: URL, vendorId: Int) -> URL {
        apiBaseUrl.appendingPathComponent("v1/vendor-storage/\(vendorId).js")
    }

    @MainActor
    public static func load(vendor: GvlVendor, apiBaseUrl: URL?, session: URLSession = .shared) async -> VendorStorageState {
        if let hit = cache[vendor.id] { return hit }
        let direct = vendor.deviceStorageDisclosureUrl.flatMap { s -> URL? in
            guard let u = URL(string: s), u.scheme?.lowercased() == "https" else { return nil }
            return u
        }
        // Nothing declared and nothing to fetch.
        if vendor.deviceStorageDisclosureUrl?.isEmpty != false {
            cache[vendor.id] = .empty
            return .empty
        }
        var items: [VendorStorageItem]?
        if let base = apiBaseUrl {
            items = await fetch(edgeURL(apiBaseUrl: base, vendorId: vendor.id), session: session)
        }
        if items == nil, let direct {
            items = await fetch(direct, session: session)
        }
        guard let items else { return .failed }
        let state: VendorStorageState = items.isEmpty ? .empty : .loaded(items)
        cache[vendor.id] = state
        return state
    }

    static func fetch(_ url: URL, session: URLSession) async -> [VendorStorageItem]? {
        var req = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: timeout)
        req.setValue("application/json", forHTTPHeaderField: "accept")
        guard let (data, response) = try? await session.data(for: req),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              data.count <= maxBytes else { return nil }
        return parse(data)
    }

    #if DEBUG
    @MainActor static func resetCache() { cache = [:] }
    #endif
}

// MARK: - QR code (CoreImage, offline)

/// A crisp black-on-white QR code of `text`, drawn on the device (no network).
struct VendorQRCode: View {
    let text: String

    var body: some View {
        if let img = Self.image(text) {
            img.interpolation(.none).resizable().scaledToFit()
        } else {
            Color.white
        }
    }

    static func image(_ text: String) -> Image? {
        #if canImport(CoreImage)
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "M"
        guard let out = f.outputImage,
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return Image(decorative: cg, scale: 1)
        #else
        return nil
        #endif
    }
}

// MARK: - flow layout (the data-category chips)

struct VendorFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let h = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1))
        let w = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? w, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.items {
                let s = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
                x += s.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for (i, v) in subviews.enumerated() {
            let s = v.sizeThatFits(.unspecified)
            if !rows[rows.count - 1].items.isEmpty && rows[rows.count - 1].width + spacing + s.width > width {
                rows.append(Row())
            }
            var r = rows[rows.count - 1]
            r.width += (r.items.isEmpty ? 0 : spacing) + s.width
            r.height = max(r.height, s.height)
            r.items.append(i)
            rows[rows.count - 1] = r
        }
        return rows.filter { !$0.items.isEmpty }
    }
}
