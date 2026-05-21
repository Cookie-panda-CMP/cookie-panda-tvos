import Foundation

/// Bundled default translations. Mirrors:
///   sdks/web/src/i18n.ts
///   sdks/flutter/cookie_panda/lib/src/i18n.dart
///   apps/admin-api/app/banner/translations.py
public enum Translations {
    public static let defaults: [String: [String: String]] = [
        "en": [
            "title": "We use cookies",
            "message": "We use cookies to make this app work and improve your experience. You can accept all, reject non-essential, or customize your preferences.",
            "accept_text": "Accept all",
            "reject_text": "Reject all",
            "settings_text": "Customize",
        ],
        "de": [
            "title": "Wir verwenden Cookies",
            "message": "Wir verwenden Cookies, damit diese App funktioniert und Ihre Erfahrung verbessert wird.",
            "accept_text": "Alle akzeptieren",
            "reject_text": "Alle ablehnen",
            "settings_text": "Anpassen",
        ],
        "fr": [
            "title": "Nous utilisons des cookies",
            "message": "Nous utilisons des cookies pour faire fonctionner cette app et améliorer votre expérience.",
            "accept_text": "Tout accepter",
            "reject_text": "Tout refuser",
            "settings_text": "Personnaliser",
        ],
        "es": [
            "title": "Usamos cookies",
            "message": "Usamos cookies para que esta app funcione y mejorar tu experiencia.",
            "accept_text": "Aceptar todo",
            "reject_text": "Rechazar todo",
            "settings_text": "Personalizar",
        ],
        "it": [
            "title": "Utilizziamo i cookie",
            "message": "Utilizziamo i cookie per far funzionare questa app e migliorare la tua esperienza.",
            "accept_text": "Accetta tutto",
            "reject_text": "Rifiuta tutto",
            "settings_text": "Personalizza",
        ],
        "nl": [
            "title": "We gebruiken cookies",
            "message": "We gebruiken cookies om deze app te laten werken en uw ervaring te verbeteren.",
            "accept_text": "Alles accepteren",
            "reject_text": "Alles weigeren",
            "settings_text": "Aanpassen",
        ],
        "pt": [
            "title": "Usamos cookies",
            "message": "Usamos cookies para fazer este aplicativo funcionar e melhorar sua experiência.",
            "accept_text": "Aceitar tudo",
            "reject_text": "Recusar tudo",
            "settings_text": "Personalizar",
        ],
        "pl": [
            "title": "Używamy plików cookie",
            "message": "Używamy plików cookie, aby ta aplikacja działała i aby poprawić Twoje wrażenia.",
            "accept_text": "Akceptuj wszystkie",
            "reject_text": "Odrzuć wszystkie",
            "settings_text": "Dostosuj",
        ],
        "ja": [
            "title": "Cookieの使用について",
            "message": "本アプリの動作および体験向上のためにCookieを使用しています。",
            "accept_text": "すべて受け入れる",
            "reject_text": "すべて拒否",
            "settings_text": "カスタマイズ",
        ],
        "ar": [
            "title": "نستخدم ملفات تعريف الارتباط",
            "message": "نستخدم ملفات تعريف الارتباط لتشغيل هذا التطبيق وتحسين تجربتك.",
            "accept_text": "قبول الكل",
            "reject_text": "رفض الكل",
            "settings_text": "تخصيص",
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
}
