import Foundation
import ObjectiveC.runtime

/// One App Attribution Partner (analytics / MMP). Implementations stay
/// side-effect-free until `apply` and report a missing partner SDK as
/// "not available" so detection is a pure runtime class check.
public protocol AapAdapter {
    /// Stable lower-case id, e.g. "appsflyer".
    var id: String { get }
    /// True when the partner SDK is linked into the app.
    var isAvailable: Bool { get }
    /// Push the consent signals into the partner SDK.
    func apply(_ consent: DmaConsent)
}

/// Fans a `DmaConsent` out to every App Attribution Partner SDK linked into the
/// app. Partners are detected via `NSClassFromString` and called through their
/// published ObjC consent selectors, so Cookie Panda never hard-links an MMP
/// and the host needs *no custom code*: link the partner SDK and consent flows.
///
/// Call `forward` once on init (after writing the `IABTCF_*` keys) and again on
/// every consent change.
public enum AapForwarder {
    private static var extra: [AapAdapter] = []
    private static let lock = NSLock()

    private static var builtIn: [AapAdapter] {
        [
            FirebaseAdapter(),
            AppsFlyerAdapter(),
            AdjustAdapter(),
            SingularAdapter(),
            BranchAdapter(),
            KochavaAdapter(),
        ]
    }

    /// Register a custom adapter (an MMP we don't ship a built-in for yet).
    public static func register(_ adapter: AapAdapter) {
        lock.lock(); defer { lock.unlock() }
        extra.append(adapter)
    }

    private static func all() -> [AapAdapter] {
        lock.lock(); defer { lock.unlock() }
        return builtIn + extra
    }

    /// Ids of every partner SDK currently linked.
    public static func available() -> [String] {
        all().filter { $0.isAvailable }.map { $0.id }
    }

    /// Forward consent to every detected partner. Never throws.
    public static func forward(_ consent: DmaConsent) {
        for adapter in all() where adapter.isAvailable {
            adapter.apply(consent)
        }
    }
}

// MARK: - ObjC runtime call helpers
//
// NSInvocation is unavailable in Swift, so dynamic selectors are dispatched by
// casting the method IMP to a precisely-typed C function. Every call is guarded
// by `responds(to:)`, so an absent or renamed selector is a safe no-op.

enum ObjCBridge {
    static func present(_ className: String) -> Bool { NSClassFromString(className) != nil }

    /// True when `cls` answers the given **class** method.
    private static func classResponds(_ cls: AnyClass, _ sel: Selector) -> Bool {
        guard let meta = object_getClass(cls) else { return false }
        return class_respondsToSelector(meta, sel)
    }

    /// Return a class's `shared`/`getInstance`-style singleton, if any.
    static func sharedInstance(
        _ className: String,
        selectors: [String] = ["shared", "sharedInstance", "getInstance"]
    ) -> AnyObject? {
        guard let cls: AnyClass = NSClassFromString(className),
              let meta: AnyClass = object_getClass(cls) else { return nil }
        for name in selectors {
            let sel = NSSelectorFromString(name)
            guard classResponds(cls, sel),
                  let imp = class_getMethodImplementation(meta, sel) else { continue }
            typealias Fn = @convention(c) (AnyObject, Selector) -> Unmanaged<AnyObject>?
            let fn = unsafeBitCast(imp, to: Fn.self)
            return fn(cls, sel)?.takeUnretainedValue()
        }
        return nil
    }

    /// Invoke a class method `selector:` taking a single BOOL.
    @discardableResult
    static func classBool(_ className: String, _ selectorName: String, _ value: Bool) -> Bool {
        guard let cls: AnyClass = NSClassFromString(className),
              let meta: AnyClass = object_getClass(cls) else { return false }
        let sel = NSSelectorFromString(selectorName)
        guard classResponds(cls, sel),
              let imp = class_getMethodImplementation(meta, sel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, ObjCBool) -> Void
        unsafeBitCast(imp, to: Fn.self)(cls, sel, ObjCBool(value))
        return true
    }

    /// Invoke a class method `selector:` taking a single object.
    @discardableResult
    static func classObject(_ className: String, _ selectorName: String, _ value: AnyObject) -> Bool {
        guard let cls: AnyClass = NSClassFromString(className),
              let meta: AnyClass = object_getClass(cls) else { return false }
        let sel = NSSelectorFromString(selectorName)
        guard classResponds(cls, sel),
              let imp = class_getMethodImplementation(meta, sel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        unsafeBitCast(imp, to: Fn.self)(cls, sel, value)
        return true
    }

    /// Invoke an instance method `selector:` taking a single BOOL.
    @discardableResult
    static func instanceBool(_ target: AnyObject, _ selectorName: String, _ value: Bool) -> Bool {
        let sel = NSSelectorFromString(selectorName)
        guard let cls: AnyClass = object_getClass(target),
              class_respondsToSelector(cls, sel),
              let imp = class_getMethodImplementation(cls, sel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, ObjCBool) -> Void
        unsafeBitCast(imp, to: Fn.self)(target, sel, ObjCBool(value))
        return true
    }

    /// Invoke an instance method `a:b:c:` taking three BOOLs (Branch DMA).
    @discardableResult
    static func instanceBool3(_ target: AnyObject, _ selectorName: String, _ a: Bool, _ b: Bool, _ c: Bool) -> Bool {
        let sel = NSSelectorFromString(selectorName)
        guard let cls: AnyClass = object_getClass(target),
              class_respondsToSelector(cls, sel),
              let imp = class_getMethodImplementation(cls, sel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, ObjCBool, ObjCBool, ObjCBool) -> Void
        unsafeBitCast(imp, to: Fn.self)(target, sel, ObjCBool(a), ObjCBool(b), ObjCBool(c))
        return true
    }
}

// MARK: - Built-in adapters

/// Google Analytics for Firebase — required by the Gold app track. The ObjC
/// `+[FIRAnalytics setConsent:]` takes a dictionary of string consent keys.
struct FirebaseAdapter: AapAdapter {
    let id = "firebase"
    var isAvailable: Bool { ObjCBridge.present("FIRAnalytics") }
    func apply(_ c: DmaConsent) {
        func v(_ granted: Bool) -> String { granted ? "granted" : "denied" }
        let consent: NSDictionary = [
            "analytics_storage": v(c.analyticsStorage),
            "ad_storage": v(c.adStorage),
            "ad_user_data": v(c.adUserData),
            "ad_personalization": v(c.adPersonalization),
        ]
        ObjCBridge.classObject("FIRAnalytics", "setConsent:", consent)
    }
}

/// AppsFlyer — enable TCF data collection so it consumes the `IABTCF_*` keys
/// Cookie Panda already wrote on this device.
struct AppsFlyerAdapter: AapAdapter {
    let id = "appsflyer"
    var isAvailable: Bool { ObjCBridge.present("AppsFlyerLib") }
    func apply(_ c: DmaConsent) {
        guard let shared = ObjCBridge.sharedInstance("AppsFlyerLib") else { return }
        ObjCBridge.instanceBool(shared, "setEnableTCFDataCollection:", c.gdprApplies)
    }
}

/// Adjust — measurement consent gate.
struct AdjustAdapter: AapAdapter {
    let id = "adjust"
    var isAvailable: Bool { ObjCBridge.present("Adjust") }
    func apply(_ c: DmaConsent) {
        ObjCBridge.classBool("Adjust", "trackMeasurementConsent:", c.adStorage)
    }
}

/// Singular — `limitDataSharing:` when the user withholds ad-data consent.
struct SingularAdapter: AapAdapter {
    let id = "singular"
    var isAvailable: Bool { ObjCBridge.present("Singular") }
    func apply(_ c: DmaConsent) {
        ObjCBridge.classBool("Singular", "limitDataSharing:", !c.adUserData)
    }
}

/// Branch — `setDMAParamsForEEA:adPersonalizationConsent:adUserDataUsageConsent:`.
struct BranchAdapter: AapAdapter {
    let id = "branch"
    var isAvailable: Bool { ObjCBridge.present("Branch") }
    func apply(_ c: DmaConsent) {
        guard let shared = ObjCBridge.sharedInstance("Branch") else { return }
        ObjCBridge.instanceBool3(
            shared,
            "setDMAParamsForEEA:adPersonalizationConsent:adUserDataUsageConsent:",
            c.gdprApplies, c.adPersonalization, c.adUserData
        )
    }
}

/// Kochava — intelligent-consent gate on the ad-user-data signal.
struct KochavaAdapter: AapAdapter {
    let id = "kochava"
    var isAvailable: Bool { ObjCBridge.present("KVATracker") }
    func apply(_ c: DmaConsent) {
        guard let shared = ObjCBridge.sharedInstance("KVATracker") else { return }
        ObjCBridge.instanceBool(shared, "setIntelligentConsentGranted:", c.adUserData)
    }
}
