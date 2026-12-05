import XCTest
@testable import CookiePanda

/// `behavior.tv_layout` / `behavior.button_shape`: parsing, fallbacks, the
/// bar → panel rule under TCF and the radii table shared by every TV SDK.
final class TvLayoutTests: XCTestCase {
    func testParsesEveryLayout() {
        for layout in TvLayout.allCases {
            XCTAssertEqual(TvLayout(setting: layout.rawValue), layout)
        }
    }

    func testUnknownLayoutIsTheCard() {
        XCTAssertEqual(TvLayout(setting: nil), .card)
        XCTAssertEqual(TvLayout(setting: "sidebar"), .card)
        XCTAssertEqual(TvLayout(setting: ""), .card)
        XCTAssertEqual(TvLayout(setting: 3), .card)
        XCTAssertEqual(TvLayout(setting: NSNull()), .card)
    }

    func testParsesEveryShape() {
        for shape in ButtonShape.allCases {
            XCTAssertEqual(ButtonShape(setting: shape.rawValue), shape)
        }
    }

    func testUnknownShapeIsThePill() {
        XCTAssertEqual(ButtonShape(setting: nil), .pill)
        XCTAssertEqual(ButtonShape(setting: "circle"), .pill)
        XCTAssertEqual(ButtonShape(setting: true), .pill)
    }

    func testBarIsThePanelUnderTcf() {
        XCTAssertEqual(TvLayout.bar.resolved(tcfApplies: true), .panel)
        XCTAssertEqual(TvLayout.bar.resolved(tcfApplies: false), .bar)
        for layout in TvLayout.allCases where layout != .bar {
            XCTAssertEqual(layout.resolved(tcfApplies: true), layout)
            XCTAssertEqual(layout.resolved(tcfApplies: false), layout)
        }
    }

    func testRadiiTable() {
        XCTAssertEqual(ButtonShape.pill.radii, .init(button: nil, card: 28, purposesBox: 16, qr: 10, row: 12))
        XCTAssertEqual(ButtonShape.rounded.radii, .init(button: 10, card: 16, purposesBox: 12, qr: 8, row: 10))
        XCTAssertEqual(ButtonShape.square.radii, .init(button: 0, card: 4, purposesBox: 2, qr: 0, row: 0))
    }

    func testDefaultsAreCardAndPill() {
        let c = BannerConfig()
        XCTAssertEqual(c.tvLayout, .card)
        XCTAssertEqual(c.buttonShape, .pill)
    }

    func testConfigReadsBehavior() throws {
        let api = CookiePandaAPI(baseUrl: URL(string: "https://edge.example")!)
        let set = try api.decodeConfig(from: JSONSerialization.data(withJSONObject: [
            "banner": ["behavior": ["tv_layout": "drawer", "button_shape": "square", "tv_qr": true]],
        ]))
        XCTAssertEqual(set.banner.tvLayout, .drawer)
        XCTAssertEqual(set.banner.buttonShape, .square)

        let unset = try api.decodeConfig(from: JSONSerialization.data(withJSONObject: ["banner": [:]]))
        XCTAssertEqual(unset.banner.tvLayout, .card)
        XCTAssertEqual(unset.banner.buttonShape, .pill)

        let unknown = try api.decodeConfig(from: JSONSerialization.data(withJSONObject: [
            "banner": ["behavior": ["tv_layout": "BAR", "button_shape": 7]],
        ]))
        XCTAssertEqual(unknown.banner.tvLayout, .card)
        XCTAssertEqual(unknown.banner.buttonShape, .pill)
    }

    /// The config keeps "bar" as sent; the SDK resolves it once TCF is known.
    func testBarUnderTcfConfig() throws {
        let api = CookiePandaAPI(baseUrl: URL(string: "https://edge.example")!)
        let eu = try api.decodeConfig(from: JSONSerialization.data(withJSONObject: [
            "gdpr_applies": true, "tcf_enabled": true,
            "banner": ["behavior": ["tv_layout": "bar"]],
        ]))
        XCTAssertTrue(eu.tcfApplies)
        XCTAssertEqual(eu.banner.tvLayout, .bar)
        XCTAssertEqual(eu.banner.tvLayout.resolved(tcfApplies: eu.tcfApplies), .panel)

        let us = try api.decodeConfig(from: JSONSerialization.data(withJSONObject: [
            "country": "US", "banner": ["behavior": ["tv_layout": "bar"]],
        ]))
        XCTAssertFalse(us.tcfApplies)
        XCTAssertEqual(us.banner.tvLayout.resolved(tcfApplies: us.tcfApplies), .bar)
    }
}
