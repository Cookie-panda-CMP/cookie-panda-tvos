import XCTest
@testable import CookiePanda

/// The category/purpose → Google DMA signal mapping that feeds every App
/// Attribution Partner. Pure logic — no partner SDK required.
final class DmaConsentTests: XCTestCase {

    func testAcceptAllGrantsEverySignal() {
        let c = DmaConsent.from(
            advertising: true, analytics: true,
            purposes: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], gdprApplies: true
        )
        XCTAssertTrue(c.adStorage)
        XCTAssertTrue(c.adUserData)
        XCTAssertTrue(c.adPersonalization)
        XCTAssertTrue(c.analyticsStorage)
    }

    func testRejectAllDeniesEverySignal() {
        let c = DmaConsent.from(advertising: false, analytics: false, purposes: [], gdprApplies: true)
        XCTAssertFalse(c.adStorage)
        XCTAssertFalse(c.adUserData)
        XCTAssertFalse(c.adPersonalization)
        XCTAssertFalse(c.analyticsStorage)
    }

    func testCategoryOnlyCollapsesAdSignals() {
        let c = DmaConsent.from(advertising: true, analytics: false, purposes: [], gdprApplies: true)
        XCTAssertTrue(c.adStorage)
        XCTAssertTrue(c.adUserData)
        XCTAssertTrue(c.adPersonalization)
        XCTAssertFalse(c.analyticsStorage)
    }

    func testGranularUserDataNeedsP1andP7() {
        let c = DmaConsent.from(advertising: true, analytics: false, purposes: [1, 2], gdprApplies: true)
        XCTAssertTrue(c.adStorage)
        XCTAssertFalse(c.adUserData)        // missing P7
        XCTAssertFalse(c.adPersonalization) // missing P3+P4
    }

    func testGranularPersonalizationNeedsP3andP4() {
        let c = DmaConsent.from(advertising: true, analytics: false, purposes: [1, 3, 4, 7], gdprApplies: true)
        XCTAssertTrue(c.adUserData)
        XCTAssertTrue(c.adPersonalization)
    }

    func testStringsPreserved() {
        let c = DmaConsent.from(
            advertising: true, analytics: true, purposes: [1, 7],
            gdprApplies: false, tcString: "CXYZ", acString: "2~1.2~dv.3"
        )
        XCTAssertEqual(c.tcString, "CXYZ")
        XCTAssertEqual(c.acString, "2~1.2~dv.3")
        XCTAssertFalse(c.gdprApplies)
    }
}
