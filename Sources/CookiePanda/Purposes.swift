import Foundation

/// The IAB TCF v2.2 standard purposes (1–11) and special features (1–2), with
/// the user-facing names + descriptions shown in the Customize ("layer 2")
/// screen. These are standardised by the TCF policy, so they're bundled (no
/// network needed); vendor details come from the GVL.
public struct ConsentPurpose: Identifiable, Sendable {
    public let id: Int
    public let name: String
    public let detail: String
    /// Standard TCF "illustrations" — plain-language examples for the purpose
    /// (IAB validator policy check #15). Bundled to match the GVL's standard
    /// texts. Empty for special features (the GVL ships none).
    public let illustrations: [String]

    public init(id: Int, name: String, detail: String, illustrations: [String] = []) {
        self.id = id
        self.name = name
        self.detail = detail
        self.illustrations = illustrations
    }
}

public enum TCFCatalog {
    /// LI-eligible purposes under TCF v2.2 — legitimate interest is permitted
    /// ONLY for 2, 7, 8, 9, 10, 11 (never the personalisation purposes 3–6).
    public static let liEligiblePurposes: Set<Int> = [2, 7, 8, 9, 10, 11]

    /// IAB purposes 1–11 with the standard names, descriptions and illustrations.
    public static let purposes: [ConsentPurpose] = [
        ConsentPurpose(id: 1, name: "Store and/or access information on a device",
            detail: "Cookies, device identifiers or other information can be stored or accessed on your device for the purposes presented to you.",
            illustrations: ["Most purposes explained in this notice rely on the storage or accessing of information from your device when you use an app or visit a website. For example, a vendor or publisher might need to store a cookie on your device during your first visit, to be able to recognise your device during your next visits."]),
        ConsentPurpose(id: 2, name: "Use limited data to select advertising",
            detail: "Advertising can be shown using non-precise data such as your approximate location, content you're viewing, or your device type.",
            illustrations: ["An advertisement about a fresh food delivery service is shown while you read an article about healthy eating, based only on the content of the page you are looking at."]),
        ConsentPurpose(id: 3, name: "Create profiles for personalised advertising",
            detail: "Information about your activity can be combined into a profile so that tailored advertising can be shown to you.",
            illustrations: ["A profile is built about you and your interests to show you personalised advertisements, based on, for example, the online content you consume and the products you have bought."]),
        ConsentPurpose(id: 4, name: "Use profiles to select personalised advertising",
            detail: "Advertising can be tailored to you based on a profile built from your activity.",
            illustrations: ["An advertisement for a sale on running shoes is shown to you because a profile built about you indicated you were previously looking at running shoes on a retailer's mobile app."]),
        ConsentPurpose(id: 5, name: "Create profiles to personalise content",
            detail: "Information about your activity can be combined into a profile so that tailored content can be shown to you.",
            illustrations: ["A profile is built about you and your interests to show you personalised content that is more relevant to you, based on the online content you consume."]),
        ConsentPurpose(id: 6, name: "Use profiles to select personalised content",
            detail: "Content can be tailored to you based on a profile built from your activity.",
            illustrations: ["Articles about a city are shown to you on a news app because a profile built about you indicated you were interested in travel to that city."]),
        ConsentPurpose(id: 7, name: "Measure advertising performance",
            detail: "The performance and effectiveness of ads you see or interact with can be measured.",
            illustrations: ["You have clicked on an advertisement about a discount on a music streaming service: the vendor of the ad wants to measure whether you, and others who clicked, went on to subscribe."]),
        ConsentPurpose(id: 8, name: "Measure content performance",
            detail: "The performance and effectiveness of content you see or interact with can be measured.",
            illustrations: ["You have read an article on how to start a vegetable garden: the publisher wants to measure how many readers, like you, read the whole article or only a portion of it."]),
        ConsentPurpose(id: 9, name: "Understand audiences through statistics",
            detail: "Reports can be generated based on combinations of data to understand audiences and improve services.",
            illustrations: ["The owner of an online bookstore wants to understand the types of visitors looking at their store, aggregating data such as age range and interests to adapt its offering."]),
        ConsentPurpose(id: 10, name: "Develop and improve services",
            detail: "Your data can be used to improve existing systems and software and to develop new products.",
            illustrations: ["A technology platform working with a social media provider observes a growth in mobile app users and improves the app to make it run faster on those devices."]),
        ConsentPurpose(id: 11, name: "Use limited data to select content",
            detail: "Content can be shown using non-precise data such as your approximate location or content you're viewing.",
            illustrations: ["A travel magazine has published an article about new attractions in a city; the article is shown first to readers whose approximate location suggests they live in that region."]),
    ]

    /// Special features — OFF by default; must be explicitly opted into.
    public static let specialFeatures: [ConsentPurpose] = [
        ConsentPurpose(id: 1, name: "Use precise geolocation data",
            detail: "Your precise location (within a few metres) can be used in support of the purposes shown."),
        ConsentPurpose(id: 2, name: "Actively scan device characteristics for identification",
            detail: "Your device can be identified based on a scan of its unique combination of characteristics."),
    ]
}
