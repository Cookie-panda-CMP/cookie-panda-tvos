import XCTest
@testable import CookiePanda

/// GPP parity with the web SDK and the IAB reference library: every vector in
/// sdks/gpp-test-vectors.json (generated from @iabgpp/cmpapi) must match.
final class GPPTests: XCTestCase {

    private struct Vectors: Decodable {
        struct Section: Decodable { let id: Int; let advertising, analytics, gpc, child: Bool; let expected: String }
        struct Full: Decodable { let sections: [Int]; let tcString: String?; let advertising, analytics, gpc: Bool; let expected: String }
        let header: [String: String]
        let sections: [Section]
        let full: [Full]
    }

    private func vectors() throws -> Vectors {
        // Bundled copy of the shared sdks/gpp-test-vectors.json (see Package.swift).
        let url = try XCTUnwrap(Bundle.module.url(forResource: "gpp-test-vectors", withExtension: "json"))
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Vectors.self, from: data)
    }

    func testHeaderVectors() throws {
        for (ids, want) in try vectors().header {
            XCTAssertEqual(GppEncoder.encodeHeader(ids.split(separator: ",").map { Int($0)! }), want, ids)
        }
    }

    func testSectionVectors() throws {
        let v = try vectors()
        XCTAssertEqual(v.sections.count, 256)
        for s in v.sections {
            let c = GppEncoder.StateConsent.from(advertising: s.advertising, analytics: s.analytics, gpc: s.gpc, knownChild: s.child)
            XCTAssertEqual(GppEncoder.encodeSection(s.id, c, gpc: s.gpc), s.expected, "\(s)")
        }
    }

    func testFullVectors() throws {
        for f in try vectors().full {
            let out = GppEncoder.build(sections: f.sections, advertising: f.advertising, analytics: f.analytics,
                                       gpc: f.gpc, tcString: f.tcString)
            XCTAssertEqual(out.gppString, f.expected, "\(f.sections)")
        }
    }

    func testJurisdiction() {
        XCTAssertEqual(GppJurisdiction.sections(country: "DE", region: nil, override: nil), [2])
        XCTAssertEqual(GppJurisdiction.sections(country: "US", region: "CA", override: nil), [7, 8])
        XCTAssertEqual(GppJurisdiction.sections(country: "US", region: "WA", override: nil), [7])
        XCTAssertEqual(GppJurisdiction.sections(country: "PK", region: nil, override: nil), [])
        XCTAssertEqual(GppJurisdiction.sections(country: "PK", region: nil, override: "gdpr"), [2])
        XCTAssertEqual(GppJurisdiction.sections(country: "US", region: "CA", override: nil, forced: [7]), [7])
    }

    func testKeysWriteAndClear() {
        let d = UserDefaults(suiteName: "gpp-test")!
        d.removePersistentDomain(forName: "gpp-test")
        let tc = "CQr0dEAQr0dEAIDABAENC0FsAP_gAAAABaYAAAAAAAA"
        let eu = GppEncoder.build(sections: [2], advertising: true, analytics: true, tcString: tc)
        IABGPPKeys.write(into: d, eu, applicable: eu.sectionIds)
        XCTAssertEqual(d.string(forKey: "IABGPP_HDR_GppString"), "DBABMA~" + tc)
        XCTAssertEqual(d.string(forKey: "IABGPP_GppSID"), "2")
        XCTAssertEqual(d.string(forKey: "IABGPP_HDR_Sections"), "2")
        XCTAssertEqual(d.string(forKey: "IABGPP_2_String"), tc)
        XCTAssertEqual(d.integer(forKey: "IABGPP_HDR_Version"), 1)

        let ca = GppEncoder.build(sections: [7, 8], advertising: false, analytics: false, tcString: nil)
        IABGPPKeys.write(into: d, ca, applicable: ca.sectionIds)
        XCTAssertEqual(d.string(forKey: "IABGPP_GppSID"), "7_8")
        XCTAssertNil(d.string(forKey: "IABGPP_2_String"), "a stale EU section must not survive")
        XCTAssertEqual(CookiePandaSDK.getAdParams(from: d).gpp, "DBACLYA~CVVVVVVVVQBY.QA~BVVVVUBY.QA")
        XCTAssertEqual(CookiePandaSDK.getAdParams(from: d).gppSid, [7, 8])

        let none = GppEncoder.build(sections: [], advertising: true, analytics: true, tcString: nil)
        IABGPPKeys.write(into: d, none, applicable: none.sectionIds)
        XCTAssertTrue(d.dictionaryRepresentation().keys.filter { $0.hasPrefix("IABGPP_") }.isEmpty)
    }
}
