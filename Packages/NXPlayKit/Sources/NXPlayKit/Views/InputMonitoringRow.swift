import IOKit.hid
import SwiftUI

/// Each keyboard as a player reads the keyboards through IOHID, which needs Input Monitoring. macOS gives it to NX
/// Play, which starts the game, so NX Play asks when the option is chosen: asked by the game at its first play, the
/// keyboards stayed one player until it started again.
struct InputMonitoringRow: View {
    @State private var access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)

    var body: some View {
        LabeledContent("Input Monitoring") {
            if access == kIOHIDAccessTypeGranted {
                Text("Allowed").foregroundStyle(.secondary)
            } else if access == kIOHIDAccessTypeDenied {
                // macOS asks only once: after that the switch is in System Settings
                Button("Open Privacy Settings\u{2026}") { NSWorkspace.shared.open(Self.privacySettings) }
            } else {
                Button("Allow\u{2026}") { Self.request() }
            }
        }
        .onAppear { Self.askOnce() }
        // the switch is flipped in System Settings, so look again on coming back
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
        .task {
            // macOS's prompt doesn't say when it's answered; it's short-lived, so look a few times
            var looks = 0
            while looks < 30, access != kIOHIDAccessTypeGranted {
                try? await Task.sleep(for: .seconds(1))
                refresh()
                looks += 1
            }
        }
    }

    private func refresh() { access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) }

    /// Choosing the option is asking for it, so the prompt comes then, not at an Allow button's press.
    private static func askOnce() {
        if IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeUnknown { request() }
    }

    private static func request() { _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) }

    private static let privacySettings = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
}
