import Foundation

/// The IAB TCF v2.2 standard purposes (1–11) and special features (1–2), with
/// the user-facing names + descriptions shown in the Customize ("layer 2")
/// screen. These are standardised by the TCF policy, so they're bundled (no
/// network needed); vendor details come from the GVL.
public struct ConsentPurpose: Identifiable, Sendable {
    public let id: Int
    public let name: String
    public let detail: String
}

public enum TCFCatalog {
    /// IAB purposes 1–11. Consent-only (we don't claim legitimate interest).
    public static let purposes: [ConsentPurpose] = [
        ConsentPurpose(id: 1, name: "Store and/or access information on a device",
            detail: "Cookies, device identifiers or other information can be stored or accessed on your device for the purposes presented to you."),
        ConsentPurpose(id: 2, name: "Use limited data to select advertising",
            detail: "Advertising can be shown using non-precise data such as your approximate location, content you're viewing, or your device type."),
        ConsentPurpose(id: 3, name: "Create profiles for personalised advertising",
            detail: "Information about your activity can be combined into a profile so that tailored advertising can be shown to you."),
        ConsentPurpose(id: 4, name: "Use profiles to select personalised advertising",
            detail: "Advertising can be tailored to you based on a profile built from your activity."),
        ConsentPurpose(id: 5, name: "Create profiles to personalise content",
            detail: "Information about your activity can be combined into a profile so that tailored content can be shown to you."),
        ConsentPurpose(id: 6, name: "Use profiles to select personalised content",
            detail: "Content can be tailored to you based on a profile built from your activity."),
        ConsentPurpose(id: 7, name: "Measure advertising performance",
            detail: "The performance and effectiveness of ads you see or interact with can be measured."),
        ConsentPurpose(id: 8, name: "Measure content performance",
            detail: "The performance and effectiveness of content you see or interact with can be measured."),
        ConsentPurpose(id: 9, name: "Understand audiences through statistics",
            detail: "Reports can be generated based on combinations of data to understand audiences and improve services."),
        ConsentPurpose(id: 10, name: "Develop and improve services",
            detail: "Your data can be used to improve existing systems and software and to develop new products."),
        ConsentPurpose(id: 11, name: "Use limited data to select content",
            detail: "Content can be shown using non-precise data such as your approximate location or content you're viewing."),
    ]

    /// Special features — OFF by default; must be explicitly opted into.
    public static let specialFeatures: [ConsentPurpose] = [
        ConsentPurpose(id: 1, name: "Use precise geolocation data",
            detail: "Your precise location (within a few metres) can be used in support of the purposes shown."),
        ConsentPurpose(id: 2, name: "Actively scan device characteristics for identification",
            detail: "Your device can be identified based on a scan of its unique combination of characteristics."),
    ]
}
