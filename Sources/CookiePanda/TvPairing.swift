import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// "Choose on your phone" — TV consent by QR code (`behavior.tv_qr`, default on).
//
// The TV asks the edge for a one-time code (`POST /v1/tv/pair`), shows the QR
// image the edge renders and polls `GET /v1/tv/pair/{code}`. The phone page
// (`/tv/{code}`) runs the web SDK for the TV's country and hands the decision
// back; the TV applies it through its normal commit — TC string, GPP, IABTCF_
// keys and `/v1/consents` with THIS device's subject id.

/// A pairing code issued by the edge.
public struct TvPairInfo: Sendable, Equatable {
    public let code: String
    public let displayCode: String
    public let secret: String
    public let url: String
    public let entryUrl: String
    public let qrUrl: String
    public let expiresIn: Int
    public let pollInterval: Int

    init?(json: [String: Any]) {
        guard let code = json["code"] as? String, !code.isEmpty,
              let secret = json["secret"] as? String, !secret.isEmpty else { return nil }
        self.code = code
        self.displayCode = json["display_code"] as? String ?? code
        self.secret = secret
        self.url = json["url"] as? String ?? ""
        self.entryUrl = json["entry_url"] as? String ?? ""
        self.qrUrl = json["qr_url"] as? String ?? ""
        self.expiresIn = (json["expires_in"] as? NSNumber)?.intValue ?? 600
        self.pollInterval = max(2, (json["poll_interval"] as? NSNumber)?.intValue ?? 3)
    }
}

/// What the phone decided. `selection` is nil when the phone saw no TCF.
public struct TvPairResult {
    public let categories: ConsentCategories
    public let selection: TcfSelection?
}

/// `state`: pending | scanned | done | expired.
public struct TvPairStatus {
    public let state: String
    public let result: TvPairResult?

    init(json: [String: Any]) {
        state = json["state"] as? String ?? "expired"
        guard let r = json["result"] as? [String: Any] else { result = nil; return }
        let c = r["categories"] as? [String: Any] ?? [:]
        let categories = ConsentCategories(
            necessary: true,
            analytics: c["analytics"] as? Bool ?? false,
            advertising: c["advertising"] as? Bool ?? false,
            preferences: c["preferences"] as? Bool ?? false
        )
        var selection: TcfSelection?
        if let s = r["selection"] as? [String: Any] {
            func ids(_ k: String) -> Set<Int> {
                Set(((s[k] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }.filter { $0 > 0 })
            }
            selection = TcfSelection(
                purposes: ids("purposes"), specialFeatures: ids("specialFeatures"), vendors: ids("vendors"),
                acProviders: ids("acProviders"), purposeLI: ids("purposeLI"), vendorLI: ids("vendorLI")
            )
        }
        result = TvPairResult(categories: categories, selection: selection)
    }
}

public extension CookiePandaAPI {
    /// `POST /v1/tv/pair` — nil when the edge can't be reached.
    func createPair(token: String, deviceId: String, locale: String) async -> TvPairInfo? {
        var req = URLRequest(url: baseUrl.appendingPathComponent("v1/tv/pair"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["token": token, "device_id": deviceId, "locale": locale])
        guard let (data, response) = try? await URLSession.shared.data(for: req),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return TvPairInfo(json: json)
    }

    /// `GET /v1/tv/pair/{code}` — nil on a network error (keep polling).
    func pairStatus(code: String, secret: String) async -> TvPairStatus? {
        var comps = URLComponents(url: baseUrl.appendingPathComponent("v1/tv/pair").appendingPathComponent(code), resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "secret", value: secret)]
        guard let url = comps?.url,
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return TvPairStatus(json: json)
    }

    /// Raw bytes of a URL (the pairing QR PNG).
    func fetchData(_ urlString: String) async -> Data? {
        guard let url = URL(string: urlString),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}

/// The SDK's own words for the phone handoff, in the 10 bundled languages.
public struct TvQrTexts: Equatable, Sendable {
    public var qrTitle: String
    public var qrHint: String
    public var waitTitle: String
    public var waitText: String
    public var waitBack: String
    public var doneTitle: String
    public var doneText: String
    public var privacyText: String

    /// `lang` is a language code ("de", "pt-BR"); falls back to English.
    public static func forLanguage(_ lang: String?) -> TvQrTexts {
        let base = (lang ?? "en").lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "en"
        return table[base] ?? table["en"]!
    }

    static let table: [String: TvQrTexts] = [
        "en": TvQrTexts(
            qrTitle: "Choose on your phone",
            qrHint: "Scan the code, or go to {url} and enter:",
            waitTitle: "Finish on your phone",
            waitText: "Your phone is connected. Your choices will appear here as soon as you save them.",
            waitBack: "Choose on the TV instead",
            doneTitle: "Choices saved",
            doneText: "Set from your phone. You can change them anytime in {privacy}.",
            privacyText: "Privacy choices"
        ),
        "de": TvQrTexts(
            qrTitle: "Auf dem Smartphone auswählen",
            qrHint: "Scannen Sie den Code oder öffnen Sie {url} und geben Sie ein:",
            waitTitle: "Auf dem Smartphone abschließen",
            waitText: "Ihr Smartphone ist verbunden. Ihre Auswahl erscheint hier, sobald Sie sie speichern.",
            waitBack: "Stattdessen am Fernseher auswählen",
            doneTitle: "Auswahl gespeichert",
            doneText: "Auf Ihrem Smartphone festgelegt. Sie können sie jederzeit unter „{privacy}“ ändern.",
            privacyText: "Datenschutzeinstellungen"
        ),
        "fr": TvQrTexts(
            qrTitle: "Choisir sur votre téléphone",
            qrHint: "Scannez le code, ou allez sur {url} et saisissez :",
            waitTitle: "Terminez sur votre téléphone",
            waitText: "Votre téléphone est connecté. Vos choix s'afficheront ici dès que vous les aurez enregistrés.",
            waitBack: "Choisir plutôt sur la TV",
            doneTitle: "Choix enregistrés",
            doneText: "Définis depuis votre téléphone. Vous pouvez les modifier à tout moment dans {privacy}.",
            privacyText: "Choix de confidentialité"
        ),
        "es": TvQrTexts(
            qrTitle: "Elige en tu teléfono",
            qrHint: "Escanea el código, o ve a {url} e introduce:",
            waitTitle: "Termina en tu teléfono",
            waitText: "Tu teléfono está conectado. Tus opciones aparecerán aquí en cuanto las guardes.",
            waitBack: "Elegir en la TV",
            doneTitle: "Opciones guardadas",
            doneText: "Elegidas desde tu teléfono. Puedes cambiarlas cuando quieras en {privacy}.",
            privacyText: "Opciones de privacidad"
        ),
        "it": TvQrTexts(
            qrTitle: "Scegli sul telefono",
            qrHint: "Inquadra il codice, oppure vai su {url} e inserisci:",
            waitTitle: "Completa sul telefono",
            waitText: "Il telefono è collegato. Le tue scelte appariranno qui appena le salvi.",
            waitBack: "Scegli sulla TV",
            doneTitle: "Scelte salvate",
            doneText: "Impostate dal telefono. Puoi modificarle in qualsiasi momento in {privacy}.",
            privacyText: "Scelte sulla privacy"
        ),
        "nl": TvQrTexts(
            qrTitle: "Kies op uw telefoon",
            qrHint: "Scan de code, of ga naar {url} en voer in:",
            waitTitle: "Rond af op uw telefoon",
            waitText: "Uw telefoon is verbonden. Uw keuzes verschijnen hier zodra u ze opslaat.",
            waitBack: "Toch op de tv kiezen",
            doneTitle: "Keuzes opgeslagen",
            doneText: "Ingesteld via uw telefoon. U kunt ze altijd wijzigen via {privacy}.",
            privacyText: "Privacykeuzes"
        ),
        "pt": TvQrTexts(
            qrTitle: "Escolha no seu celular",
            qrHint: "Escaneie o código ou acesse {url} e digite:",
            waitTitle: "Conclua no seu celular",
            waitText: "Seu celular está conectado. Suas escolhas vão aparecer aqui assim que você salvar.",
            waitBack: "Escolher na TV",
            doneTitle: "Escolhas salvas",
            doneText: "Definidas pelo seu celular. Você pode alterá-las a qualquer momento em {privacy}.",
            privacyText: "Opções de privacidade"
        ),
        "pl": TvQrTexts(
            qrTitle: "Wybierz na telefonie",
            qrHint: "Zeskanuj kod lub wejdź na {url} i wpisz:",
            waitTitle: "Dokończ na telefonie",
            waitText: "Twój telefon jest połączony. Twoje wybory pojawią się tutaj, gdy tylko je zapiszesz.",
            waitBack: "Wybierz jednak na telewizorze",
            doneTitle: "Wybory zapisane",
            doneText: "Ustawione na telefonie. Możesz je zmienić w dowolnej chwili w sekcji {privacy}.",
            privacyText: "Wybory dotyczące prywatności"
        ),
        "ja": TvQrTexts(
            qrTitle: "スマートフォンで選択",
            qrHint: "コードを読み取るか、{url} にアクセスして次のコードを入力してください：",
            waitTitle: "スマートフォンで完了してください",
            waitText: "スマートフォンが接続されました。保存すると、選択内容がここに反映されます。",
            waitBack: "テレビで選択する",
            doneTitle: "選択を保存しました",
            doneText: "スマートフォンで設定されました。「{privacy}」からいつでも変更できます。",
            privacyText: "プライバシーの選択"
        ),
        "ar": TvQrTexts(
            qrTitle: "اختر من هاتفك",
            qrHint: "امسح الرمز، أو انتقل إلى {url} وأدخل:",
            waitTitle: "أكمل من هاتفك",
            waitText: "هاتفك متصل. ستظهر اختياراتك هنا بمجرد حفظها.",
            waitBack: "الاختيار من التلفزيون بدلًا من ذلك",
            doneTitle: "تم حفظ الاختيارات",
            doneText: "تم تحديدها من هاتفك. يمكنك تغييرها في أي وقت من {privacy}.",
            privacyText: "خيارات الخصوصية"
        ),
    ]
}

/// The QR panel beside the layer-1 buttons: title, image, hint and the code.
struct TvQrPanel: View {
    /// Sizes in points (1080p px). `card` is design "B"; panel and full are the
    /// other `behavior.tv_layout`s that keep the QR code in a column.
    struct Metrics {
        let title: CGFloat, qr: CGFloat, hint: CGFloat, code: CGFloat, width: CGFloat, spacing: CGFloat
        static let card = Metrics(title: 24, qr: 200, hint: 18, code: 36, width: 296, spacing: 20)
        static let panel = Metrics(title: 22, qr: 170, hint: 17, code: 30, width: 288, spacing: 14)
        static let full = Metrics(title: 28, qr: 240, hint: 20, code: 42, width: 400, spacing: 24)
    }

    let pair: TvPairInfo
    let image: Image?
    let texts: TvQrTexts
    let color: Color
    var metrics: Metrics = .card
    /// Corner radius of the white QR tile (`behavior.button_shape`).
    var qrRadius: CGFloat = 10

    var body: some View {
        VStack(spacing: metrics.spacing) {
            Text(texts.qrTitle)
                .font(.system(size: metrics.title, weight: .bold))
                .foregroundStyle(color)
                .multilineTextAlignment(.center)
            TvQrTile(image: image, size: metrics.qr, radius: qrRadius)
            Text(texts.qrHint.replacingOccurrences(of: "{url}", with: pair.entryUrl))
                .font(.system(size: metrics.hint))
                .lineSpacing(4)
                .foregroundStyle(color.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(pair.displayCode)
                .font(.system(size: metrics.code, weight: .bold, design: .monospaced))
                .kerning(metrics.code / 12)
                .foregroundStyle(color)
                .padding(.top, -metrics.code / 3)
        }
        .frame(width: metrics.width)
    }
}

/// The QR code beside its text, for the drawer (QR 112) and the bar (QR 100).
struct TvQrRow: View {
    struct Metrics {
        let title: CGFloat, qr: CGFloat, hint: CGFloat, code: CGFloat, gap: CGFloat
        static let drawer = Metrics(title: 20, qr: 112, hint: 17, code: 24, gap: 22)
        static let bar = Metrics(title: 17, qr: 100, hint: 15, code: 22, gap: 20)
    }

    let pair: TvPairInfo
    let image: Image?
    let texts: TvQrTexts
    let color: Color
    let metrics: Metrics
    var qrRadius: CGFloat = 10

    var body: some View {
        HStack(alignment: .center, spacing: metrics.gap) {
            TvQrTile(image: image, size: metrics.qr, radius: qrRadius)
            VStack(alignment: .leading, spacing: 2) {
                Text(texts.qrTitle)
                    .font(.system(size: metrics.title, weight: .bold))
                    .foregroundStyle(color)
                Text(texts.qrHint.replacingOccurrences(of: "{url}", with: pair.entryUrl))
                    .font(.system(size: metrics.hint))
                    .lineSpacing(2)
                    .foregroundStyle(color.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
                Text(pair.displayCode)
                    .font(.system(size: metrics.code, weight: .bold, design: .monospaced))
                    .kerning(metrics.code / 12)
                    .foregroundStyle(color)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The white tile the QR image sits on.
struct TvQrTile: View {
    let image: Image?
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(Color.white)
            if let image {
                image.interpolation(.none).resizable().scaledToFit().padding(size * 0.02)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Shown once the phone has scanned the code. The button (or Menu/Back)
/// returns to the TV banner.
struct TvWaitingView: View {
    let config: BannerConfig
    let texts: TvQrTexts
    let onBack: () -> Void

    var body: some View {
        // The banner's card language (design "B"): a white card over the app.
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 16) {
                ProgressView().tint(ink).padding(.bottom, 4)
                Text(texts.waitTitle)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                Text(texts.waitText)
                    .font(.system(size: 22))
                    .lineSpacing(6)
                    .foregroundStyle(ink.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button(texts.waitBack, action: onBack)
                    .buttonStyle(TVConsentButtonStyle(config: config))
                    .padding(.top, 20)
            }
            .padding(52)
            .frame(width: 800)
            .background(RoundedRectangle(cornerRadius: config.buttonShape.radii.card).fill(config.backgroundColor.swiftUIColor))
        }
        #if os(tvOS)
        .onExitCommand(perform: onBack)
        #endif
    }

    private var ink: Color { config.textColor.swiftUIColor }
}

/// "Choices saved" — a non-focusable toast, top trailing, after the phone decided.
struct TvSavedToast: View {
    let texts: TvQrTexts

    var body: some View {
        VStack {
            HStack {
                Spacer()
                HStack(spacing: 18) {
                    ZStack {
                        Circle().fill(Color(red: 0.13, green: 0.63, blue: 0.42)).frame(width: 40, height: 40)
                        Image(systemName: "checkmark").font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(texts.doneTitle).font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
                        Text(texts.doneText.replacingOccurrences(of: "{privacy}", with: texts.privacyText))
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.75))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: 480, alignment: .leading)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 22)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color(red: 0.08, green: 0.09, blue: 0.11).opacity(0.95)))
            }
            Spacer()
        }
        .padding(48)
        .allowsHitTesting(false)
    }
}

#if canImport(UIKit)
func tvQrImage(_ data: Data?) -> Image? {
    guard let data, let ui = UIImage(data: data) else { return nil }
    return Image(uiImage: ui)
}
#elseif canImport(AppKit)
func tvQrImage(_ data: Data?) -> Image? {
    guard let data, let ns = NSImage(data: data) else { return nil }
    return Image(nsImage: ns)
}
#endif
