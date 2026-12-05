import XCTest
import SwiftUI
@testable import CookiePanda

final class TvPairingTests: XCTestCase {
    func testParsesTheEdgeCreateResponse() throws {
        let json: [String: Any] = [
            "code": "YLYGNS", "display_code": "YLY GNS", "secret": "s3",
            "url": "https://edge.cookiepanda.app/tv/YLYGNS", "entry_url": "edge.cookiepanda.app/tv",
            "qr_url": "https://edge.cookiepanda.app/v1/tv/pair/YLYGNS/qr.png", "expires_in": 600, "poll_interval": 1,
        ]
        let info = try XCTUnwrap(TvPairInfo(json: json))
        XCTAssertEqual(info.displayCode, "YLY GNS")
        XCTAssertEqual(info.pollInterval, 2) // never faster than every 2 s
        XCTAssertNil(TvPairInfo(json: ["error": "unknown token"]))
    }

    func testParsesADoneResultWithATcfSelection() throws {
        let st = TvPairStatus(json: [
            "state": "done",
            "result": [
                "categories": ["necessary": true, "analytics": false, "advertising": false, "preferences": true],
                "selection": ["purposes": [1], "specialFeatures": [], "vendors": [755], "purposeLI": [], "vendorLI": [], "acProviders": []],
            ],
        ])
        XCTAssertEqual(st.state, "done")
        let r = try XCTUnwrap(st.result)
        XCTAssertTrue(r.categories.preferences)
        XCTAssertFalse(r.categories.analytics)
        XCTAssertEqual(r.selection?.purposes, [1])
        XCTAssertEqual(r.selection?.vendors, [755])
    }

    func testNoSelectionOutsideTcf() {
        let st = TvPairStatus(json: ["state": "done", "result": ["categories": ["analytics": true]]])
        XCTAssertNil(st.result?.selection)
        XCTAssertEqual(st.result?.categories.analytics, true)
        XCTAssertNil(TvPairStatus(json: ["state": "scanned"]).result)
    }

    func testTextsFallBackToEnglish() {
        XCTAssertEqual(TvQrTexts.forLanguage("de-AT").doneTitle, "Auswahl gespeichert")
        XCTAssertEqual(TvQrTexts.forLanguage("sv").doneTitle, "Choices saved")
    }

    /// Renders the 1080p screens to PNG when CP_SNAPSHOT_DIR is set (visual check only).
    @MainActor
    func testSnapshotsWhenAsked() throws {
        guard let dir = ProcessInfo.processInfo.environment["CP_SNAPSHOT_DIR"] ?? ProcessInfo.processInfo.environment["SIMCTL_CHILD_CP_SNAPSHOT_DIR"] else {
            throw XCTSkip("set CP_SNAPSHOT_DIR to render")
        }
        let info = try XCTUnwrap(TvPairInfo(json: [
            "code": "YLYGNS", "display_code": "YLY GNS", "secret": "s", "entry_url": "edge.cookiepanda.app/tv", "qr_url": "",
        ]))
        let qrPath = ProcessInfo.processInfo.environment["CP_QR_PNG"] ?? ""
        let qr = tvQrImage(FileManager.default.contents(atPath: qrPath))
        var config = BannerConfig()
        config.message = Translations.forLocale("en")["message"] ?? config.message
        let texts = TvQrTexts.forLanguage("en")
        var views: [(String, AnyView)] = [
            ("tvos-1-banner", AnyView(CookiePandaBannerView(config: config, vendorCount: 12, onAcceptAll: {}, onRejectAll: {}, qr: info, qrImage: qr, qrTexts: texts))),
            ("tvos-2-waiting", AnyView(TvWaitingView(config: config, texts: texts, onBack: {}))),
            ("tvos-3-toast", AnyView(ZStack { Color.gray; TvSavedToast(texts: texts) })),
        ]
        // behavior.tv_layout × behavior.button_shape.
        for (layout, shape) in [(TvLayout.panel, ButtonShape.rounded), (.drawer, .square), (.bar, .rounded), (.full, .pill), (.card, .square)] {
            var c = config
            c.tvLayout = layout
            c.buttonShape = shape
            var banner = CookiePandaBannerView(config: c, vendorCount: 12, onAcceptAll: {}, onRejectAll: {},
                                               onShowVendors: {}, qr: info, qrImage: qr, qrTexts: texts)
            banner.previewFocusAccept = true
            views.append(("tvos-layout-\(layout.rawValue)-\(shape.rawValue)", AnyView(ZStack { Color.gray; banner })))
        }
        for (name, view) in views {
            let r = ImageRenderer(content: view.frame(width: 1920, height: 1080))
            r.scale = 1
            let data = try XCTUnwrap(r.uiImage?.pngData())
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
    }
}
