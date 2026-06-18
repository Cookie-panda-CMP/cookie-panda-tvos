import Foundation

/// Google Additional Consent (AC v2) string.
/// Format: `2~<consented ids>~dv.<disclosed ids>`, each list sorted ascending.
/// Port of `encodeAcString` (`sdks/web/src/atp.ts`).
public func encodeAcString(_ consented: Set<Int>, _ disclosed: Set<Int>) -> String {
    func join(_ s: Set<Int>) -> String { s.sorted().map(String.init).joined(separator: ".") }
    return "2~\(join(consented))~dv.\(join(disclosed))"
}
