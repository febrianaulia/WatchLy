import SwiftUI

@main
struct WatchLyiPadApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(WatchLyTheme.netflixRed)
        }
    }
}
