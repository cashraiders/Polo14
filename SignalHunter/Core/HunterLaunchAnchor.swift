import SwiftUI
import UserNotifications

final class HunterLaunchAnchor: NSObject, UIApplicationDelegate {
    func application(
        _ app: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        prepareUserNotificationCenter(app)
        app.registerForRemoteNotifications()
        return true
    }

    private func prepareUserNotificationCenter(_ application: UIApplication) {
        UNUserNotificationCenter.current().delegate = self

        let notePerms: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(
            options: notePerms,
            completionHandler: { _, _ in }
        )
    }

    func application(
        _ app: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken fcmToken: Data
    ) {
        let token = fcmToken.map { String(format: "%02.2hhx", $0) }.joined()
        UserDefaults.standard.set(token, forKey: "DeviceToken")
    }

    func application(
        _ app: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {}
}
