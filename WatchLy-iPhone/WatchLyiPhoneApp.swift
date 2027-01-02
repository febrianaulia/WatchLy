import SwiftUI
import UIKit

enum WatchLyOrientationLock {
    static var supportedMask: UIInterfaceOrientationMask = .portrait

    @MainActor
    static func lock(_ mask: UIInterfaceOrientationMask) {
        supportedMask = mask
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                var vc = window.rootViewController
                while let current = vc {
                    current.setNeedsUpdateOfSupportedInterfaceOrientations()
                    vc = current.presentedViewController
                }
            }
            let preferences = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mask)
            windowScene.requestGeometryUpdate(preferences) { _ in }
        }
    }
}

final class WatchLyAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        WatchLyOrientationLock.supportedMask
    }
}

@main
struct WatchLyiPhoneApp: App {
    @UIApplicationDelegateAdaptor(WatchLyAppDelegate.self) private var appDelegate

    init() {
        WatchLyStorageManager.configureURLCache()
    }

    @State private var showsIntro = true

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(WatchLyTheme.textPrimary)
                .overlay { if showsIntro { WatchLyIntro { showsIntro = false } } }
                .onAppear {
                    WatchLyOrientationLock.lock(.portrait)
                    WatchLyStorageManager.purgeDefaultWebKitData()
                }
        }
    }
}
