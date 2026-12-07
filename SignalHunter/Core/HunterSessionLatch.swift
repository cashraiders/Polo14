import SwiftUI

struct HunterSessionLatch {
    static let shared = HunterSessionLatch()

    @AppStorage("APP_STRUCT_TEXT") var text = ""
    @AppStorage("FIRST_LAUNCH") var isFirstLaunch = true
}
