import XCTest
@testable import CookiePanda

/// Parity with the verified web/Flutter encoder — identical TC/AC strings for
/// identical inputs proves the Swift port is spec-valid (the reference vectors
/// round-trip through the official `@iabtcf/core` decoder).
final class TCFEncoderTests: XCTestCase {

    private func date2026() -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = 6; c.day = 17; c.hour = 10; c.minute = 0; c.second = 0
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: c)!
    }

    func testAcceptAllTCParity() {
        let tc = encodeTcfCore(TcfInput(
            cmpId: 300, cmpVersion: 2,
            consentLanguage: "EN", publisherCountryCode: "DE",
            vendorListVersion: 200,
            purposeConsents: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
            specialFeatureOptIns: [1, 2],
            vendorConsents: [1, 2, 3, 755, 800],
            disclosedVendors: [1, 2, 3, 755, 800],
            created: date2026(), lastUpdated: date2026()
        ))
        XCTAssertEqual(
            tc,
            "CQl-GFAQl-GFAEsACAENDIEsAP_gAAAAAAYgGQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAAAEAAAAAA.IGQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAAAAEA"
        )
    }

    func testRejectAllTCParity() {
        let tc = encodeTcfCore(TcfInput(
            cmpId: 300, cmpVersion: 2,
            consentLanguage: "EN", publisherCountryCode: "FR",
            vendorListVersion: 200,
            disclosedVendors: [1, 2, 3],
            created: date2026(), lastUpdated: date2026()
        ))
        XCTAssertEqual(tc, "CQl-GFAQl-GFAEsACAENDIEgAAAAAAAAAAqIAAAAAAAA.IABu")
    }

    func testAcStringParity() {
        XCTAssertEqual(encodeAcString([100, 50, 200], [100, 50, 200, 999]), "2~50.100.200~dv.50.100.200.999")
        XCTAssertEqual(encodeAcString([], [100, 50, 200]), "2~~dv.50.100.200")
    }
}
