import SwiftUI
import CookiePanda

/// Minimal host app to preview the tvOS consent banner on the simulator.
@main
struct CookiePandaExampleApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(.sRGB, red: 0.05, green: 0.06, blue: 0.08, opacity: 1).ignoresSafeArea()
                CookiePandaBannerView(
                    config: BannerConfig(),
                    onAcceptAll: {},
                    onRejectAll: {}
                )
            }
        }
    }
}
