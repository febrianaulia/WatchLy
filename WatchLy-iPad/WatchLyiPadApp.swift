import SwiftUI

@main
struct WatchLyiPadApp: App {
    init() {
        WatchLyStorageManager.configureURLCache()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(WatchLyTheme.textPrimary)
                .onAppear {
                    WatchLyStorageManager.purgeDefaultWebKitData()
                }
        }
    }
}
