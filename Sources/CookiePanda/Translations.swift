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
            "message": "We and our [[{vendors} ]]third-party vendors store and/or access information on your device — such as cookies, device identifiers and IP address — and process personal data (for example browsing data and unique identifiers) for the purposes shown under Customize, including personalised advertising, content and measurement. Your choice applies to this app only. You can withdraw or change your consent at any time, as easily as you gave it, from Privacy choices.",
            "accept_text": "Accept all",
            "reject_text": "Reject all",
            "settings_text": "Customize",
            "vendors_text": "See our [[{vendors} ]]vendors",
            "privacy_text": "Privacy choices",
        ],
        "de": [
            "title": "Wir verwenden Cookies",
            "message": "Wir und unsere [[{vendors} ]]Drittanbieter speichern Informationen auf Ihrem Gerät und/oder greifen darauf zu – etwa Cookies, Gerätekennungen und Ihre IP-Adresse – und verarbeiten personenbezogene Daten (zum Beispiel Nutzungsdaten und eindeutige Kennungen) für die unter „Anpassen“ aufgeführten Zwecke, darunter personalisierte Werbung, personalisierte Inhalte und Messung. Ihre Entscheidung gilt nur für diese App. Sie können Ihre Einwilligung jederzeit widerrufen oder ändern – so einfach, wie Sie sie erteilt haben – über „Datenschutzeinstellungen“.",
            "accept_text": "Alle akzeptieren",
            "reject_text": "Alle ablehnen",
            "settings_text": "Anpassen",
            "vendors_text": "Unsere [[{vendors} ]]Anbieter ansehen",
            "privacy_text": "Datenschutzeinstellungen",
        ],
        "fr": [
            "title": "Nous utilisons des cookies",
            "message": "Nous et nos [[{vendors} ]]fournisseurs tiers stockons des informations sur votre appareil et/ou y accédons — cookies, identifiants d'appareil et adresse IP — et traitons des données personnelles (par exemple des données de navigation et des identifiants uniques) pour les finalités indiquées sous « Personnaliser », dont la publicité personnalisée, les contenus personnalisés et la mesure. Votre choix ne s'applique qu'à cette application. Vous pouvez retirer ou modifier votre consentement à tout moment, aussi facilement que vous l'avez donné, depuis « Choix de confidentialité ».",
            "accept_text": "Tout accepter",
            "reject_text": "Tout refuser",
            "settings_text": "Personnaliser",
            "vendors_text": "Voir nos [[{vendors} ]]fournisseurs",
            "privacy_text": "Choix de confidentialité",
        ],
        "es": [
            "title": "Usamos cookies",
            "message": "Nosotros y nuestros [[{vendors} ]]proveedores externos almacenamos información en tu dispositivo o accedemos a ella —como cookies, identificadores del dispositivo y la dirección IP— y tratamos datos personales (por ejemplo, datos de navegación e identificadores únicos) para las finalidades que se muestran en «Personalizar», incluidas la publicidad personalizada, el contenido personalizado y la medición. Tu elección se aplica solo a esta aplicación. Puedes retirar o cambiar tu consentimiento en cualquier momento, con la misma facilidad con la que lo diste, desde «Opciones de privacidad».",
            "accept_text": "Aceptar todo",
            "reject_text": "Rechazar todo",
            "settings_text": "Personalizar",
            "vendors_text": "Ver nuestros [[{vendors} ]]proveedores",
            "privacy_text": "Opciones de privacidad",
        ],
        "it": [
            "title": "Utilizziamo i cookie",
            "message": "Noi e i nostri [[{vendors} ]]fornitori terzi archiviamo informazioni sul tuo dispositivo e/o vi accediamo — come cookie, identificativi del dispositivo e indirizzo IP — e trattiamo dati personali (ad esempio dati di navigazione e identificativi univoci) per le finalità indicate in «Personalizza», tra cui pubblicità personalizzata, contenuti personalizzati e misurazione. La tua scelta vale solo per questa app. Puoi revocare o modificare il consenso in qualsiasi momento, con la stessa facilità con cui lo hai prestato, da «Scelte sulla privacy».",
            "accept_text": "Accetta tutto",
            "reject_text": "Rifiuta tutto",
            "settings_text": "Personalizza",
            "vendors_text": "Vedi i nostri [[{vendors} ]]fornitori",
            "privacy_text": "Scelte sulla privacy",
        ],
        "nl": [
            "title": "We gebruiken cookies",
            "message": "Wij en onze [[{vendors} ]]externe leveranciers slaan informatie op uw apparaat op en/of hebben er toegang toe — zoals cookies, apparaat-ID's en uw IP-adres — en verwerken persoonsgegevens (bijvoorbeeld surfgedrag en unieke identificatiegegevens) voor de doeleinden die onder 'Aanpassen' staan, waaronder gepersonaliseerde advertenties, gepersonaliseerde content en meting. Uw keuze geldt alleen voor deze app. U kunt uw toestemming op elk moment intrekken of wijzigen, net zo eenvoudig als u die hebt gegeven, via 'Privacykeuzes'.",
            "accept_text": "Alles accepteren",
            "reject_text": "Alles weigeren",
            "settings_text": "Aanpassen",
            "vendors_text": "Bekijk onze [[{vendors} ]]leveranciers",
            "privacy_text": "Privacykeuzes",
        ],
        "pt": [
            "title": "Usamos cookies",
            "message": "Nós e nossos [[{vendors} ]]fornecedores terceiros armazenamos informações no seu dispositivo e/ou acessamos essas informações — como cookies, identificadores de dispositivo e endereço IP — e tratamos dados pessoais (por exemplo, dados de navegação e identificadores únicos) para as finalidades mostradas em «Personalizar», incluindo publicidade personalizada, conteúdo personalizado e medição. Sua escolha vale somente para este aplicativo. Você pode retirar ou alterar seu consentimento a qualquer momento, com a mesma facilidade com que o deu, em «Opções de privacidade».",
            "accept_text": "Aceitar tudo",
            "reject_text": "Recusar tudo",
            "settings_text": "Personalizar",
            "vendors_text": "Ver nossos [[{vendors} ]]fornecedores",
            "privacy_text": "Opções de privacidade",
        ],
        "pl": [
            "title": "Używamy plików cookie",
            "message": "My i nasi [[{vendors} ]]zewnętrzni dostawcy przechowujemy informacje na Twoim urządzeniu lub uzyskujemy do nich dostęp — takie jak pliki cookie, identyfikatory urządzenia i adres IP — oraz przetwarzamy dane osobowe (na przykład dane o przeglądaniu i unikalne identyfikatory) w celach wskazanych w sekcji „Dostosuj”, w tym spersonalizowanych reklam, spersonalizowanych treści i pomiaru. Twój wybór dotyczy wyłącznie tej aplikacji. W każdej chwili możesz wycofać lub zmienić zgodę — równie łatwo, jak jej udzielono — w sekcji „Wybory dotyczące prywatności”.",
            "accept_text": "Akceptuj wszystkie",
            "reject_text": "Odrzuć wszystkie",
            "settings_text": "Dostosuj",
            "vendors_text": "Zobacz naszych [[{vendors} ]]dostawców",
            "privacy_text": "Wybory dotyczące prywatności",
        ],
        "ja": [
            "title": "Cookieの使用について",
            "message": "当社および第三者ベンダー[[（{vendors}社）]]は、Cookie・端末識別子・IPアドレスなどの情報をお客様の端末に保存し、または端末上の情報にアクセスし、パーソナライズド広告・パーソナライズドコンテンツ・効果測定を含む「カスタマイズ」に記載の目的のために個人データ（例：閲覧データ、固有識別子）を処理します。お客様の選択は本アプリにのみ適用されます。同意はいつでも、与えたときと同じ簡単さで「プライバシーの選択」から撤回または変更できます。",
            "accept_text": "すべて受け入れる",
            "reject_text": "すべて拒否",
            "settings_text": "カスタマイズ",
            "vendors_text": "第三者ベンダー[[（{vendors}社）]]を見る",
            "privacy_text": "プライバシーの選択",
        ],
        "ar": [
            "title": "نستخدم ملفات تعريف الارتباط",
            "message": "نقوم نحن وموردونا الخارجيون[[ البالغ عددهم {vendors}]] بتخزين معلومات على جهازك و/أو الوصول إليها — مثل ملفات تعريف الارتباط ومعرّفات الجهاز وعنوان IP — ومعالجة بيانات شخصية (مثل بيانات التصفح والمعرّفات الفريدة) للأغراض الموضحة ضمن «تخصيص»، بما في ذلك الإعلانات المخصّصة والمحتوى المخصّص والقياس. ينطبق اختيارك على هذا التطبيق فقط. يمكنك سحب موافقتك أو تغييرها في أي وقت، بنفس سهولة منحها، من «خيارات الخصوصية».",
            "accept_text": "قبول الكل",
            "reject_text": "رفض الكل",
            "settings_text": "تخصيص",
            "vendors_text": "عرض موردينا[[ البالغ عددهم {vendors}]]",
            "privacy_text": "خيارات الخصوصية",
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
