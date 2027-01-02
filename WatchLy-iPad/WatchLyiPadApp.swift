import SwiftUI

@main
struct WatchLyiPadApp: App {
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
                    WatchLyStorageManager.purgeDefaultWebKitData()
                }
        }
    }
}
