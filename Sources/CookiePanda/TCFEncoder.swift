import Foundation

/// IAB TCF v2.2 core-string encoder (on-device). A byte-for-byte Swift port of
/// the verified Dart/TS encoder (`sdks/flutter/.../tcf/encoder.dart`,
/// `sdks/web/src/tcf/encoder.ts`). Parity is locked by `TCFEncoderTests`, which
/// asserts identical output against vectors verified through `@iabtcf/core`.

struct BitWriter {
    private var bits: [UInt8] = []

    mutating func writeBool(_ v: Bool) { bits.append(v ? 1 : 0) }

    /// Unsigned integer, [width] bits, MSB first. Widths up to 53 (covers the
    /// 36-bit Created / LastUpdated deciseconds) are exact on 64-bit Int.
    mutating func writeInt(_ value: Int, _ width: Int) {
        precondition(value >= 0, "BitWriter: negative value")
        precondition(width >= 1 && width <= 53, "BitWriter: bad width")
        var i = width - 1
        while i >= 0 {
            bits.append(UInt8((value >> i) & 1))
            i -= 1
        }
    }

    /// Two 6-bit indices into A–Z for a 2-letter ISO code.
    mutating func writeAlpha2(_ code: String) {
        let upper = (code.isEmpty ? "  " : code).uppercased()
        let two = String(upper.padding(toLength: 2, withPad: " ", startingAt: 0))
        for scalar in two.unicodeScalars {
            let c = Int(scalar.value) - 65
            writeInt((c < 0 || c > 25) ? 0 : c, 6)
        }
    }

    /// Bitfield from a set of 1-indexed ids.
    mutating func writeBitfield(_ set: Set<Int>, _ length: Int) {
        guard length >= 1 else { return }
        for i in 1...length { bits.append(set.contains(i) ? 1 : 0) }
    }

    var count: Int { bits.count }

    func toBytes() -> [UInt8] {
        var out = [UInt8](repeating: 0, count: (bits.count + 7) / 8)
        for i in 0..<bits.count where bits[i] != 0 {
            out[i >> 3] |= UInt8(1 << (7 - (i & 7)))
        }
        return out
    }
}

/// Base64URL — RFC 4648, no padding.
func base64UrlEncode(_ bytes: [UInt8]) -> String {
    Data(bytes).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}

public struct TcfInput {
    public var cmpId: Int
    public var cmpVersion: Int
    public var consentLanguage: String
    public var publisherCountryCode: String
    public var vendorListVersion: Int
    public var tcfPolicyVersion: Int
    public var isServiceSpecific: Bool
    public var purposeConsents: Set<Int>
    public var purposeLITransparency: Set<Int>
    public var specialFeatureOptIns: Set<Int>
    public var purposeOneTreatment: Bool
    public var useNonStandardStacks: Bool
    public var vendorConsents: Set<Int>
    public var vendorLI: Set<Int>
    public var disclosedVendors: Set<Int>
    public var created: Date?
    public var lastUpdated: Date?

    public init(
        cmpId: Int,
        cmpVersion: Int,
        consentLanguage: String,
        publisherCountryCode: String,
        vendorListVersion: Int,
        tcfPolicyVersion: Int = 5,
        isServiceSpecific: Bool = true,
        purposeConsents: Set<Int> = [],
        purposeLITransparency: Set<Int> = [],
        specialFeatureOptIns: Set<Int> = [],
        purposeOneTreatment: Bool = false,
        useNonStandardStacks: Bool = false,
        vendorConsents: Set<Int> = [],
        vendorLI: Set<Int> = [],
        disclosedVendors: Set<Int> = [],
        created: Date? = nil,
        lastUpdated: Date? = nil
    ) {
        self.cmpId = cmpId
        self.cmpVersion = cmpVersion
        self.consentLanguage = consentLanguage
        self.publisherCountryCode = publisherCountryCode
        self.vendorListVersion = vendorListVersion
        self.tcfPolicyVersion = tcfPolicyVersion
        self.isServiceSpecific = isServiceSpecific
        self.purposeConsents = purposeConsents
        self.purposeLITransparency = purposeLITransparency
        self.specialFeatureOptIns = specialFeatureOptIns
        self.purposeOneTreatment = purposeOneTreatment
        self.useNonStandardStacks = useNonStandardStacks
        self.vendorConsents = vendorConsents
        self.vendorLI = vendorLI
        self.disclosedVendors = disclosedVendors
        self.created = created
        self.lastUpdated = lastUpdated
    }
}

private func deciseconds(_ d: Date) -> Int {
    Int((d.timeIntervalSince1970 * 1000).rounded()) / 100
}

private func writeVendorSection(_ w: inout BitWriter, _ consents: Set<Int>) {
    let mx = consents.max() ?? 0
    w.writeInt(mx, 16)        // MaxVendorId
    w.writeInt(0, 1)          // 0 = bitfield encoding
    if mx >= 1 {
        for id in 1...mx { w.writeBool(consents.contains(id)) }
    }
}

/// Encode the TCF core segment (+ Disclosed Vendors segment) into a TC string.
public func encodeTcfCore(_ input: TcfInput) -> String {
    let now = Date()
    var w = BitWriter()

    w.writeInt(2, 6)                                              // version
    w.writeInt(deciseconds(input.created ?? now), 36)            // created
    w.writeInt(deciseconds(input.lastUpdated ?? input.created ?? now), 36) // lastUpdated
    w.writeInt(input.cmpId, 12)
    w.writeInt(input.cmpVersion, 12)
    w.writeInt(0, 6)                                             // consent screen
    w.writeAlpha2(input.consentLanguage)
    w.writeInt(input.vendorListVersion, 12)
    w.writeInt(input.tcfPolicyVersion, 6)
    w.writeBool(input.isServiceSpecific)
    w.writeBool(input.useNonStandardStacks)
    w.writeBitfield(input.specialFeatureOptIns, 12)
    w.writeBitfield(input.purposeConsents, 24)
    w.writeBitfield(input.purposeLITransparency, 24)
    w.writeBool(input.purposeOneTreatment)
    w.writeAlpha2(input.publisherCountryCode)

    writeVendorSection(&w, input.vendorConsents)
    writeVendorSection(&w, input.vendorLI)

    w.writeInt(0, 12)                                            // PubRestrictions count

    var out = base64UrlEncode(w.toBytes())

    if !input.disclosedVendors.isEmpty {
        var seg = BitWriter()
        seg.writeInt(1, 3)                                       // segment type 1
        writeVendorSection(&seg, input.disclosedVendors)
        out += "." + base64UrlEncode(seg.toBytes())
    }

    return out
}
