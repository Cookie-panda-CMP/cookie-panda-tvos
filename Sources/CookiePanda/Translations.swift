import Foundation

/// Bundled default translations. Mirrors:
///   sdks/web/src/i18n.ts
///   sdks/flutter/cookie_panda/lib/src/i18n.dart
///   apps/admin-api/app/banner/translations.py
///
/// ## Layer-1 disclosure copy (TCF v2.2 policy checks #3/4/5/7/8/9/12)
///
/// The bundled `message` is not marketing copy — it is the first-layer legal
/// disclosure the IAB requires, and it must cover all seven items:
///   1. storage of / access to information ON the device (cookies, device
///      identifiers, IP address)
///   2. that personal data is processed, by the publisher AND third parties
///   3. an example of that personal data (browsing data, unique identifiers)
///   4. the purposes (personalised advertising, content, measurement) with a
///      pointer to the full standard list under Customize
///   5. the scope of consent — service-specific, "this app only"
///   6. the right to withdraw and how to exercise it
///   7. the number of third-party vendors
///
/// ## Placeholders
///
/// `{vendors}` is substituted at render time with the count of *disclosed* GVL
/// vendors — never a hardcoded figure. Because the count is unknown until the
/// GVL lands, the clause that mentions it is wrapped in `[[ … ]]`: when the
/// count is unknown the whole segment is dropped rather than printing "0".
/// See ``Translations/render(_:vendorCount:)``.
public enum Translations {
    public static let defaults: [String: [String: String]] = [
        "en": [
            "title": "We use cookies",
            "message": "We and our [[{vendors} ]]partners store and access information on your device, such as cookies and device identifiers, and process personal data like your IP address and browsing data, for the purposes below. Your choice applies to this app only. You can change or withdraw it anytime in Privacy choices.",
            "accept_text": "Accept all",
            "reject_text": "Reject all",
            "settings_text": "Customize",
            "vendors_text": "See our [[{vendors} ]]partners",
            "privacy_text": "Privacy choices",
            "purposes_label": "Purposes",
            "special_features_label": "Special features",
        ],
        "de": [
            "title": "Wir verwenden Cookies",
            "message": "Wir und unsere [[{vendors} ]]Partner speichern Informationen auf Ihrem Gerät und greifen darauf zu, etwa Cookies und Gerätekennungen, und verarbeiten personenbezogene Daten wie Ihre IP-Adresse und Nutzungsdaten für die unten genannten Zwecke. Ihre Entscheidung gilt nur für diese App. Sie können sie jederzeit unter „Datenschutzeinstellungen“ ändern oder widerrufen.",
            "accept_text": "Alle akzeptieren",
            "reject_text": "Alle ablehnen",
            "settings_text": "Anpassen",
            "vendors_text": "Unsere [[{vendors} ]]Partner ansehen",
            "privacy_text": "Datenschutzeinstellungen",
            "purposes_label": "Zwecke",
            "special_features_label": "Besondere Funktionen",
        ],
        "fr": [
            "title": "Nous utilisons des cookies",
            "message": "Nous et nos [[{vendors} ]]partenaires stockons des informations sur votre appareil et y accédons, comme les cookies et les identifiants d'appareil, et traitons des données personnelles, comme votre adresse IP et vos données de navigation, aux fins indiquées ci-dessous. Votre choix ne s'applique qu'à cette application. Vous pouvez le modifier ou le retirer à tout moment depuis « Choix de confidentialité ».",
            "accept_text": "Tout accepter",
            "reject_text": "Tout refuser",
            "settings_text": "Personnaliser",
            "vendors_text": "Voir nos [[{vendors} ]]partenaires",
            "privacy_text": "Choix de confidentialité",
            "purposes_label": "Finalités",
            "special_features_label": "Fonctionnalités spéciales",
        ],
        "es": [
            "title": "Usamos cookies",
            "message": "Nosotros y nuestros [[{vendors} ]]socios almacenamos información en tu dispositivo y accedemos a ella, como cookies e identificadores del dispositivo, y tratamos datos personales, como tu dirección IP y tus datos de navegación, para los fines indicados abajo. Tu elección se aplica solo a esta aplicación. Puedes cambiarla o retirarla en cualquier momento desde «Opciones de privacidad».",
            "accept_text": "Aceptar todo",
            "reject_text": "Rechazar todo",
            "settings_text": "Personalizar",
            "vendors_text": "Ver nuestros [[{vendors} ]]socios",
            "privacy_text": "Opciones de privacidad",
            "purposes_label": "Finalidades",
            "special_features_label": "Funciones especiales",
        ],
        "it": [
            "title": "Utilizziamo i cookie",
            "message": "Noi e i nostri [[{vendors} ]]partner archiviamo informazioni sul tuo dispositivo e vi accediamo, come cookie e identificativi del dispositivo, e trattiamo dati personali, come il tuo indirizzo IP e i dati di navigazione, per le finalità indicate sotto. La tua scelta vale solo per questa app. Puoi modificarla o revocarla in qualsiasi momento da «Scelte sulla privacy».",
            "accept_text": "Accetta tutto",
            "reject_text": "Rifiuta tutto",
            "settings_text": "Personalizza",
            "vendors_text": "Vedi i nostri [[{vendors} ]]partner",
            "privacy_text": "Scelte sulla privacy",
            "purposes_label": "Finalità",
            "special_features_label": "Funzionalità speciali",
        ],
        "nl": [
            "title": "We gebruiken cookies",
            "message": "Wij en onze [[{vendors} ]]partners slaan informatie op uw apparaat op en hebben er toegang toe, zoals cookies en apparaat-ID's, en verwerken persoonsgegevens, zoals uw IP-adres en surfgedrag, voor de doeleinden hieronder. Uw keuze geldt alleen voor deze app. U kunt deze op elk moment wijzigen of intrekken via 'Privacykeuzes'.",
            "accept_text": "Alles accepteren",
            "reject_text": "Alles weigeren",
            "settings_text": "Aanpassen",
            "vendors_text": "Bekijk onze [[{vendors} ]]partners",
            "privacy_text": "Privacykeuzes",
            "purposes_label": "Doeleinden",
            "special_features_label": "Speciale functies",
        ],
        "pt": [
            "title": "Usamos cookies",
            "message": "Nós e nossos [[{vendors} ]]parceiros armazenamos e acessamos informações no seu dispositivo, como cookies e identificadores de dispositivo, e tratamos dados pessoais, como seu endereço IP e dados de navegação, para as finalidades abaixo. Sua escolha vale somente para este aplicativo. Você pode alterar ou retirar seu consentimento a qualquer momento em «Opções de privacidade».",
            "accept_text": "Aceitar tudo",
            "reject_text": "Recusar tudo",
            "settings_text": "Personalizar",
            "vendors_text": "Ver nossos [[{vendors} ]]parceiros",
            "privacy_text": "Opções de privacidade",
            "purposes_label": "Finalidades",
            "special_features_label": "Funcionalidades especiais",
        ],
        "pl": [
            "title": "Używamy plików cookie",
            "message": "My i nasi [[{vendors} ]]partnerzy przechowujemy informacje na Twoim urządzeniu i uzyskujemy do nich dostęp, takie jak pliki cookie i identyfikatory urządzenia, oraz przetwarzamy dane osobowe, takie jak Twój adres IP i dane o przeglądaniu, w celach wymienionych poniżej. Twój wybór dotyczy wyłącznie tej aplikacji. W każdej chwili możesz go zmienić lub wycofać w sekcji „Wybory dotyczące prywatności”.",
            "accept_text": "Akceptuj wszystkie",
            "reject_text": "Odrzuć wszystkie",
            "settings_text": "Dostosuj",
            "vendors_text": "Zobacz naszych [[{vendors} ]]partnerów",
            "privacy_text": "Wybory dotyczące prywatności",
            "purposes_label": "Cele",
            "special_features_label": "Funkcje specjalne",
        ],
        "ja": [
            "title": "Cookieの使用について",
            "message": "当社およびパートナー[[（{vendors}社）]]は、Cookieや端末識別子などの情報をお客様の端末に保存し、またはアクセスし、IPアドレスや閲覧データなどの個人データを以下の目的で処理します。お客様の選択は本アプリにのみ適用されます。「プライバシーの選択」からいつでも変更または撤回できます。",
            "accept_text": "すべて受け入れる",
            "reject_text": "すべて拒否",
            "settings_text": "カスタマイズ",
            "vendors_text": "パートナー[[（{vendors}社）]]を見る",
            "privacy_text": "プライバシーの選択",
            "purposes_label": "目的",
            "special_features_label": "特別な機能",
        ],
        "ar": [
            "title": "نستخدم ملفات تعريف الارتباط",
            "message": "نقوم نحن وشركاؤنا[[ البالغ عددهم {vendors}]] بتخزين معلومات على جهازك والوصول إليها، مثل ملفات تعريف الارتباط ومعرّفات الجهاز، ومعالجة بيانات شخصية مثل عنوان IP وبيانات التصفح للأغراض المذكورة أدناه. ينطبق اختيارك على هذا التطبيق فقط. يمكنك تغييره أو سحبه في أي وقت من «خيارات الخصوصية».",
            "accept_text": "قبول الكل",
            "reject_text": "رفض الكل",
            "settings_text": "تخصيص",
            "vendors_text": "عرض شركائنا[[ البالغ عددهم {vendors}]]",
            "privacy_text": "خيارات الخصوصية",
            "purposes_label": "الأغراض",
            "special_features_label": "الميزات الخاصة",
        ],
    ]

    /// Normalise "en-US" / "fr_CA" → "en" / "fr".
    public static func normalize(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "en" }
        let lower = raw.lowercased()
        let stripped = lower.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "en"
        return stripped
    }

    /// Returns the translation map for the given locale or the English default.
    public static func forLocale(_ locale: String?) -> [String: String] {
        let key = normalize(locale)
        return defaults[key] ?? defaults["en"]!
    }

    /// Substitute the live disclosed-vendor count into a layer-1 template.
    ///
    /// - `{vendors}` → the count.
    /// - `[[ … ]]` marks the *optional* segment that only makes sense once the
    ///   count is known. With a known count the markers are stripped and the
    ///   text kept; with an unknown count (GVL still loading, or fetch failed)
    ///   the whole segment is removed, so the banner never claims "0 vendors"
    ///   or leaves a dangling number.
    ///
    /// Customer copy overrides that contain neither marker pass through
    /// unchanged, so a host that writes its own message is unaffected.
    public static func render(_ template: String, vendorCount: Int?) -> String {
        var out = template
        if let count = vendorCount, count > 0 {
            out = out.replacingOccurrences(of: "[[", with: "")
            out = out.replacingOccurrences(of: "]]", with: "")
            out = out.replacingOccurrences(of: "{vendors}", with: String(count))
        } else {
            out = stripOptionalSegments(out)
            // A bare "{vendors}" outside any marker would otherwise leak.
            out = out.replacingOccurrences(of: "{vendors}", with: "")
        }
        return out.replacingOccurrences(of: "  ", with: " ")
    }

    /// Remove every `[[ … ]]` span (markers included). Written by hand rather
    /// than with NSRegularExpression so it behaves identically on every
    /// platform port of this helper.
    private static func stripOptionalSegments(_ s: String) -> String {
        var out = ""
        var rest = Substring(s)
        while let open = rest.range(of: "[[") {
            out += rest[rest.startIndex..<open.lowerBound]
            guard let close = rest.range(of: "]]", range: open.upperBound..<rest.endIndex) else {
                // Unbalanced marker — keep the remainder verbatim.
                rest = rest[open.upperBound...]
                break
            }
            rest = rest[close.upperBound...]
        }
        out += rest
        return out
    }
}
