import XCTest
@testable import CookiePanda

/// The vendor list summary line, the details page's words and the device
/// storage disclosure parser — the same rules on every SDK.
final class VendorDetailsTests: XCTestCase {
    private func criteo() -> GvlVendor {
        GvlVendor(
            id: 91, name: "Criteo SA", purposes: [1, 2, 3, 4, 7, 9, 10], policyUrl: nil,
            urls: [(langId: "en", privacy: "https://www.criteo.com/privacy/",
                    legIntClaim: "https://www.criteo.com/privacy/how-we-use-your-data/"),
                   (langId: "fr", privacy: "https://www.criteo.com/fr/privacy/", legIntClaim: nil)],
            specialPurposes: [1, 3], features: [1, 2, 3],
            usesCookies: true, cookieMaxAgeSeconds: 33_696_000, usesNonCookieAccess: true,
            deviceStorageDisclosureUrl: "https://privacy.criteo.com/iab-europe/tcfv2/disclosure.json",
            stdRetention: 390, dataDeclaration: [1, 2, 3])
    }

    func testDurations() {
        XCTAssertEqual(VendorFormat.days(fromSeconds: 33_696_000), 390)
        XCTAssertEqual(VendorFormat.days(fromSeconds: 1), 1)          // at least one day
        XCTAssertEqual(VendorFormat.duration(days: 390), "13 months")
        XCTAssertEqual(VendorFormat.duration(days: 60), "2 months")
        XCTAssertEqual(VendorFormat.duration(days: 59), "59 days")
        XCTAssertEqual(VendorFormat.duration(days: 28), "28 days")
        XCTAssertEqual(VendorFormat.duration(days: 1), "1 day")
        XCTAssertEqual(VendorFormat.expires(nil), "Session")
        XCTAssertEqual(VendorFormat.expires(0), "Session")
        XCTAssertEqual(VendorFormat.expires(-1), "Session")
        XCTAssertEqual(VendorFormat.expires(86_400 * 30), "30 days")
    }

    func testSummaryLine() {
        XCTAssertEqual(VendorFormat.summary(criteo()),
                       "7 purposes  ·  cookies up to 13 months  ·  keeps data 13 months")
        let li = GvlVendor(id: 52, name: "Magnite, Inc.", purposes: [1], policyUrl: nil,
                           legIntPurposes: [2, 7, 10], usesCookies: true, cookieMaxAgeSeconds: 86_400 * 365,
                           stdRetention: 28)
        XCTAssertEqual(VendorFormat.summary(li),
                       "1 purpose  ·  3 on legitimate interest  ·  cookies up to 12 months  ·  keeps data 28 days")
        let bare = GvlVendor(id: 1, name: "X", purposes: [], policyUrl: nil)
        XCTAssertEqual(VendorFormat.summary(bare), "No consent purposes  ·  no cookies")
        let session = GvlVendor(id: 2, name: "Y", purposes: [1, 2], policyUrl: nil, usesCookies: true,
                                cookieMaxAgeSeconds: 0, stdRetention: 0)
        XCTAssertEqual(VendorFormat.summary(session), "2 purposes  ·  session cookies")
    }

    func testHeaderWords() {
        XCTAssertEqual(VendorFormat.subline(criteo()),
                       "IAB TCF vendor 91 · 7 purposes · 2 special purposes · 3 features")
        let one = GvlVendor(id: 5, name: "Z", purposes: [1], policyUrl: nil, specialPurposes: [1])
        XCTAssertEqual(VendorFormat.subline(one), "IAB TCF vendor 5 · 1 purpose · 1 special purpose")
        XCTAssertEqual(VendorFormat.consentLine(criteo()), "Consent for the 7 purposes below")
        XCTAssertEqual(VendorFormat.consentLine(one), "Consent for the 1 purpose below")
        XCTAssertEqual(VendorFormat.initials("Criteo SA"), "CS")
        XCTAssertEqual(VendorFormat.initials("Index Exchange Inc. "), "IE")
        XCTAssertEqual(VendorFormat.initials("Magnite, Inc."), "MI")
        XCTAssertEqual(VendorFormat.initials("OpenX"), "O")
        XCTAssertEqual(VendorFormat.hostPath("https://www.criteo.com/privacy/"), "www.criteo.com/privacy")
    }

    /// Nothing the old one-line disclosure said may go missing: the facts the
    /// details page shows come from the same fields.
    func testUrlsFollowTheLanguage() {
        let v = criteo()
        XCTAssertEqual(v.privacyUrl(locale: "fr"), "https://www.criteo.com/fr/privacy/")
        XCTAssertEqual(v.privacyUrl(locale: "de"), "https://www.criteo.com/privacy/")  // → en
        XCTAssertNil(v.legIntUrl(), "no LI purposes: no LI claim link")
    }

    func testParsesTheStorageDisclosure() throws {
        let json = """
        {"disclosures":[
          {"identifier":"uid","type":"cookie","maxAgeSeconds":33696000,"cookieRefresh":false,
           "domains":["criteo.com"],"purposes":[1,2,4]},
          {"identifier":"optout","type":"cookie","maxAgeSeconds":33696000,"domain":"criteo.com",
           "purposes":[],"description":"Stores user opt-out","optOut":true},
          {"identifier":"cto_bundle","type":"web","maxAgeSeconds":null,"domain":"*","purposes":[1]},
          {"identifier":"sdk","type":"app","maxAgeSeconds":0,"purposes":[],"description":"Remembers the session"}
        ],"domains":[{"domain":"criteo.com","use":"ads"}]}
        """
        let items = try XCTUnwrap(VendorStorage.parse(Data(json.utf8)))
        XCTAssertEqual(items.count, 4)
        XCTAssertEqual(items[0].domains, ["criteo.com"])
        XCTAssertEqual(items[1].domains, ["criteo.com"])
        XCTAssertEqual(items[2].domains, ["*"])
        XCTAssertNil(items[2].maxAgeSeconds)
        XCTAssertEqual(VendorFormat.usedFor(items[0]), "Purposes 1, 2, 4")
        XCTAssertEqual(VendorFormat.usedFor(items[1]), "Remembers your opt-out")
        XCTAssertEqual(VendorFormat.usedFor(items[2]), "Purpose 1")
        XCTAssertEqual(VendorFormat.usedFor(items[3]), "Remembers the session")
        XCTAssertEqual(VendorFormat.storageType(items[0].type), "Cookie")
        XCTAssertEqual(VendorFormat.storageType(items[2].type), "Web storage")
        XCTAssertEqual(VendorFormat.storageType(items[3].type), "App storage")
        XCTAssertEqual(VendorFormat.storageType("indexedDb"), "IndexedDb")
        XCTAssertEqual(VendorFormat.expires(items[0].maxAgeSeconds), "13 months")
        XCTAssertEqual(VendorFormat.expires(items[2].maxAgeSeconds), "Session")
        XCTAssertNil(VendorStorage.parse(Data("{\"error\":\"not found\"}".utf8)))
        XCTAssertNil(VendorStorage.parse(Data("<html>".utf8)))
        XCTAssertEqual(VendorStorage.parse(Data("{\"disclosures\":[]}".utf8)), [])
    }

    func testEdgeUrl() {
        XCTAssertEqual(VendorStorage.edgeURL(apiBaseUrl: URL(string: "https://edge.example")!, vendorId: 91).absoluteString,
                       "https://edge.example/v1/vendor-storage/91.js")
    }

    @MainActor
    func testNoDisclosureUrlIsEmptyWithoutFetching() async {
        VendorStorage.resetCache()
        let v = GvlVendor(id: 9_999, name: "No URL", purposes: [1], policyUrl: nil)
        let state = await VendorStorage.load(vendor: v, apiBaseUrl: URL(string: "https://127.0.0.1:1")!)
        XCTAssertEqual(state, .empty)
    }

    func testSpecialPurposeRetentionIsParsed() async throws {
        StubProtocol.routes = ["https://gvl.example/v.json": (200, Data("""
        {"vendorListVersion":1,"vendors":{"7":{"id":7,"name":"V","purposes":[1],
          "dataRetention":{"stdRetention":30,"purposes":{"1":10},"specialPurposes":{"2":5}}}}}
        """.utf8))]
        let api = CookiePandaAPI(baseUrl: URL(string: "https://edge.example")!, session: StubProtocol.session())
        let gvl = try await api.fetchGVL(gvlUrl: "https://gvl.example/v.json")
        let v = try XCTUnwrap(gvl.vendors.first)
        XCTAssertEqual(v.purposeRetention, [1: 10])
        XCTAssertEqual(v.specialPurposeRetention, [2: 5])
    }

    /// Edge first; on a 404 the vendor's own URL; both down → failed (not cached).
    @MainActor
    func testStorageLoadFallsBackToTheDisclosureUrlThenFails() async {
        let body = Data(#"{"disclosures":[{"identifier":"uid","type":"cookie","maxAgeSeconds":86400}]}"#.utf8)
        let v = criteo()
        let edge = URL(string: "https://edge.example")!

        VendorStorage.resetCache()
        StubProtocol.routes = ["https://edge.example/v1/vendor-storage/91.js": (200, body)]
        guard case .loaded(let a) = await VendorStorage.load(vendor: v, apiBaseUrl: edge, session: StubProtocol.session())
        else { return XCTFail("edge copy not used") }
        XCTAssertEqual(a.first?.identifier, "uid")

        VendorStorage.resetCache()
        StubProtocol.routes = ["https://edge.example/v1/vendor-storage/91.js": (404, Data("{}".utf8)),
                               v.deviceStorageDisclosureUrl!: (200, body)]
        guard case .loaded = await VendorStorage.load(vendor: v, apiBaseUrl: edge, session: StubProtocol.session())
        else { return XCTFail("no fallback to deviceStorageDisclosureUrl") }

        VendorStorage.resetCache()
        StubProtocol.routes = [:]
        let failed = await VendorStorage.load(vendor: v, apiBaseUrl: edge, session: StubProtocol.session())
        XCTAssertEqual(failed, .failed)
        XCTAssertNil(VendorStorage.cached(91), "a failure is retried next time")

        // Too big (> 512 KB) counts as a failure.
        StubProtocol.routes = [v.deviceStorageDisclosureUrl!: (200, Data(count: 600 * 1024))]
        let big = await VendorStorage.load(vendor: v, apiBaseUrl: nil, session: StubProtocol.session())
        XCTAssertEqual(big, .failed)
    }
}

/// Serves canned responses by URL; anything else is a 404.
final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var routes: [String: (Int, Data)] = [:]

    static func session() -> URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: c)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let url = request.url!
        let (code, data) = Self.routes[url.absoluteString] ?? (404, Data())
        let resp = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
