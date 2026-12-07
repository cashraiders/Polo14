import SwiftUI

@main
struct HunterTelephoneApplication: App {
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
