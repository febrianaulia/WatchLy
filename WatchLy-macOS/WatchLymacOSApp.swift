import SwiftUI
import AppKit

// MARK: - macOS Menu Bar Notifications

extension Notification.Name {
    static let watchlySelectTab = Notification.Name("watchly.macos.selectTab")
    static let watchlyOpenSearch = Notification.Name("watchly.macos.openSearch")
    static let watchlyOpenSettings = Notification.Name("watchly.macos.openSettings")
    static let watchlyRefreshCatalog = Notification.Name("watchly.macos.refreshCatalog")
}

final class WatchLyMacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct WatchLymacOSApp: App {
    @NSApplicationDelegateAdaptor(WatchLyMacAppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 980, minHeight: 640)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1380, height: 860)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About WatchLy") {
                    openWindow(id: "about-watchly")
                }
            }

            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    NotificationCenter.default.post(name: .watchlyOpenSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }

            CommandMenu("Navigate") {
                Button("Home") {
                    NotificationCenter.default.post(name: .watchlySelectTab, object: "Home")
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Series") {
                    NotificationCenter.default.post(name: .watchlySelectTab, object: "Series")
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Movies") {
                    NotificationCenter.default.post(name: .watchlySelectTab, object: "Movies")
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("My List") {
                    NotificationCenter.default.post(name: .watchlySelectTab, object: "My List")
                }
                .keyboardShortcut("4", modifiers: .command)

                Divider()

                Button("Search…") {
                    NotificationCenter.default.post(name: .watchlyOpenSearch, object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("Refresh Catalog") {
                    NotificationCenter.default.post(name: .watchlyRefreshCatalog, object: nil)
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }

        Window("About WatchLy", id: "about-watchly") {
            WatchLyAboutView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
