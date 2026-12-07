import SwiftUI
import CoreText

@main
struct HunterTelephoneApplication: App {
    @UIApplicationDelegateAdaptor(HunterLaunchAnchor.self) private var launchAnchor

    init() {
        HunterAppearance.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            HunterIngressShell {
                HunterSplash()
            } content: {
                HunterRootScreen()
            }
            .preferredColorScheme(.dark)
            .environment(\.locale, Locale(identifier: "en_US"))
            .tint(HunterAppearance.cyan)
        }
    }
}
