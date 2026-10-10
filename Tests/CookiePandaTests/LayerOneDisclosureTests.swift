import XCTest
@testable import CookiePanda

/// TCF v2.2 layer-1 disclosure (policy checks #3/4/5/7/8/9/12) and the vendor
/// count interpolation that feeds it (#12) + the layer-1 vendor link (#6).
final class LayerOneDisclosureTests: XCTestCase {
    private var en: [String: String] { Translations.defaults["en"]! }

    func testEnglishMessageCoversAllSevenDisclosures() {
        let m = en["message"]!
        // 1. storage of / access to information on the device, with examples
        XCTAssertTrue(m.contains("store and/or access information on your device"))
        XCTAssertTrue(m.contains("cookies"))
        XCTAssertTrue(m.contains("device identifiers"))
        XCTAssertTrue(m.contains("IP address"))
        // 2. personal data processed by publisher AND third parties
        XCTAssertTrue(m.contains("We and our"))
        XCTAssertTrue(m.contains("third-party vendors"))
        XCTAssertTrue(m.contains("process personal data"))
        // 3. an example of that personal data
        XCTAssertTrue(m.contains("browsing data"))
        XCTAssertTrue(m.contains("unique identifiers"))
        // 4. purposes — named in the GVL's own words by the generated line the
        //    banner appends (Layer1Disclosure), not paraphrased in the message.
        let purposes = Layer1Disclosure.line(names: GvlNames(), useStack: false,
                                             purposesLabel: "Purposes", specialFeaturesLabel: "Special features")
        XCTAssertTrue(purposes.contains("Create profiles for personalised advertising"))
        XCTAssertTrue(purposes.contains("Measure advertising performance"))
        // 5. scope — service-specific
        XCTAssertTrue(m.contains("applies to this app only"))
        // 6. withdrawal right + how
        XCTAssertTrue(m.contains("withdraw"))
        XCTAssertTrue(m.contains("as easily as you gave it"))
        XCTAssertTrue(m.contains("Privacy choices"))
        // 7. vendor count placeholder (substituted at render time)
        XCTAssertTrue(m.contains("{vendors}"))
    }

    func testEveryBundledLocaleShipsTheDisclosureKeys() {
        for (locale, table) in Translations.defaults {
            XCTAssertNotNil(table["message"], "\(locale) missing message")
            XCTAssertNotNil(table["vendors_text"], "\(locale) missing vendors_text")
            XCTAssertNotNil(table["privacy_text"], "\(locale) missing privacy_text")
            // The count clause must be both interpolatable and removable.
            XCTAssertTrue(table["message"]!.contains("{vendors}"), "\(locale) message has no count token")
            XCTAssertEqual(
                table["message"]!.components(separatedBy: "[[").count,
                table["message"]!.components(separatedBy: "]]").count,
                "\(locale) has unbalanced [[ ]] markers"
            )
        }
    }

    func testRenderSubstitutesTheLiveVendorCount() {
        let out = Translations.render(en["message"]!, vendorCount: 12)
        XCTAssertTrue(out.contains("our 12 third-party vendors"))
        XCTAssertFalse(out.contains("{vendors}"))
        XCTAssertFalse(out.contains("[["))
        XCTAssertFalse(out.contains("]]"))
    }

    /// A GVL that hasn't landed must NOT produce "0 vendors" — the clause is
    /// dropped instead, leaving the sentence grammatical.
    func testRenderDropsTheCountClauseWhenUnknown() {
        for unknown: Int? in [nil, 0] {
            let out = Translations.render(en["message"]!, vendorCount: unknown)
            XCTAssertTrue(out.contains("We and our third-party vendors store"))
            XCTAssertFalse(out.contains("0 third-party"))
            XCTAssertFalse(out.contains("{vendors}"))
            XCTAssertFalse(out.contains("[["))
        }
    }

    func testRenderLeavesCustomerCopyWithoutMarkersUntouched() {
        let custom = "Our own message, no tokens at all."
        XCTAssertEqual(Translations.render(custom, vendorCount: 12), custom)
        XCTAssertEqual(Translations.render(custom, vendorCount: nil), custom)
    }

    /// The layer-1 link label (policy check #6) uses the same interpolation.
    func testVendorLinkLabel() {
        XCTAssertEqual(Translations.render(en["vendors_text"]!, vendorCount: 12), "See our 12 vendors")
        XCTAssertEqual(Translations.render(en["vendors_text"]!, vendorCount: nil), "See our vendors")
    }

    /// Checks #18/#22/#23/#26 — the explicit consent-only statement.
    func testLegitimateInterestStatementIsAccurate() {
        let s = CustomizeView.consentOnlyStatement
        XCTAssertTrue(s.contains("No processing here relies on legitimate interest"))
        XCTAssertTrue(s.contains("object to"))
    }
}
