import SwiftUI

/// tvOS consent banner. Renders a centered modal by default — TV remotes
/// don't have a great affordance for tiny corner cards, so a full-attention
/// dialog is the right interaction. Focus rings come for free from SwiftUI
/// on tvOS; we keep button styles deliberately large.
public struct CookiePandaBannerView: View {
    let config: BannerConfig
    let onAcceptAll: () -> Void
    let onRejectAll: () -> Void

    @Environment(\.colorScheme) private var scheme

    public init(
        config: BannerConfig,
        onAcceptAll: @escaping () -> Void,
        onRejectAll: @escaping () -> Void
    ) {
        self.config = config
        self.onAcceptAll = onAcceptAll
        self.onRejectAll = onRejectAll
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 28) {
                Text(config.title)
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(textColor)

                Text(config.message)
                    .font(.system(size: 26))
                    .foregroundStyle(textColor.opacity(0.75))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 20) {
                    if config.showReject {
                        Button(action: onRejectAll) {
                            Text(config.rejectText)
                                .font(.system(size: 26, weight: .semibold))
                                .padding(.horizontal, 36)
                                .padding(.vertical, 18)
                                .frame(minWidth: 260)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }

                    Button(action: onAcceptAll) {
                        Text(config.acceptText)
                            .font(.system(size: 26, weight: .bold))
                            .padding(.horizontal, 36)
                            .padding(.vertical, 18)
                            .frame(minWidth: 260)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(config.primaryColor.swiftUIColor)
                    .controlSize(.large)
                }
                .padding(.top, 12)
            }
            .padding(60)
            .frame(maxWidth: 1100, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 32)
                    .fill(backgroundColor)
                    .shadow(color: .black.opacity(0.45), radius: 40, y: 20)
            )
            .padding(80)
        }
    }

    private var textColor: Color {
        (scheme == .dark ? config.textDarkColor : config.textColor).swiftUIColor
    }
    private var backgroundColor: Color {
        (scheme == .dark ? config.backgroundDarkColor : config.backgroundColor).swiftUIColor
    }
}
