import NXPlayKit
import SwiftUI

@main
struct NXPlayApp: App {
    @State private var library = Library.forLaunch()
    // a quit waits for playing games to save and quit
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("NX Play", id: "main") {
            RootView()
                .library(library)
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                AboutMenuItem()
            }
            CommandGroup(after: .appInfo) {
                CheckForUpdatesMenuItem()
                    .library(library)
            }
            CommandGroup(after: .appSettings) {
                SetupMenuItem()
            }
            CommandGroup(after: .appVisibility) {
                Divider()
                UninstallMenuItem()
            }
            CommandGroup(replacing: .newItem) {
                Button("Add Games Folder…") { library.addRoot() }
                    .keyboardShortcut("o")
                Button("Refresh") { library.refresh() }
                    .keyboardShortcut("r")
            }
            CommandGroup(after: .textEditing) {
                RootView.FindMenuItem()
                    .library(library)
            }
            CommandGroup(before: .toolbar) {
                ViewStyleMenuItems()
                    .library(library)
                SortFilterMenuItems()
                    .library(library)
                Divider()
                LogMenuItem()
                    .library(library)
                ConsoleMenuItem()
                    .library(library)
                Divider()
            }
            CommandGroup(before: .help) {
                ControlsButton()
                ChangelogMenuItem()
            }
            CommandMenu("Game") {
                GameMenu()
                    .library(library)
            }
            CommandMenu("Tools") {
                ToolsMenu()
                    .library(library)
            }
        }

        Window("Install & IPA", id: PackView.windowID) {
            PackView()
                .library(library)
        }
        .windowResizability(.contentSize)

        Window("Free Up Space", id: CleanupView.windowID) {
            CleanupView()
                .library(library)
        }
        .defaultSize(width: 1080, height: 780)
        .windowResizability(.contentMinSize)

        Window("Activity Log", id: ActivityView.windowID) {
            ActivityView()
                .library(library)
        }
        .defaultSize(width: 960, height: 620)

        Window("Setup", id: SetupView.windowID) {
            SetupView()
                .library(library)
        }
        .windowResizability(.contentSize)

        Window("Uninstall NX Play", id: UninstallView.windowID) {
            UninstallView()
                .library(library)
        }
        .windowResizability(.contentSize)

        Window("Game Controls", id: ControlsView.windowID) {
            ControlsView()
        }
        .windowResizability(.contentSize)

        Window("NX Play Changelog", id: ChangelogView.windowID) {
            ChangelogView()
        }
        .defaultSize(width: 620, height: 700)

        Settings {
            SettingsView()
                .library(library)
        }
    }
}
