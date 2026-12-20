import SwiftUI

@main
struct VidfastiPadApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(WatchLyTheme.netflixRed)
        }
    }
}
