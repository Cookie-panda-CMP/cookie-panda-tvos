import XCTest
@testable import CookiePanda

final class TranslationsTests: XCTestCase {
    func testNormaliseStripsRegion() {
        XCTAssertEqual(Translations.normalize("en-US"), "en")
        XCTAssertEqual(Translations.normalize("fr_CA"), "fr")
        XCTAssertEqual(Translations.normalize("DE"), "de")
        XCTAssertEqual(Translations.normalize(nil), "en")
        XCTAssertEqual(Translations.normalize(""), "en")
    }

    func testFallsBackToEnglish() {
        let unknown = Translations.forLocale("xx")
        let english = Translations.forLocale("en")
        XCTAssertEqual(unknown["title"], english["title"])
    }

    func testShipsTenLanguages() {
        XCTAssertGreaterThanOrEqual(Translations.defaults.keys.count, 10)
        for key in ["en", "de", "fr", "es", "it", "nl", "pt", "pl", "ja", "ar"] {
            XCTAssertNotNil(Translations.defaults[key], "missing locale \(key)")
            XCTAssertNotNil(Translations.defaults[key]?["accept_text"])
        }
    }
}
