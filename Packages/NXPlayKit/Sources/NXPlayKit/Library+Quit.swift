import AppKit

/// Quitting NX Play while a game plays: each game is asked to quit as Stop asks it (Job+Stop.swift), so it saves on
/// its way out, and NX Play quits once they have, or after Job.quitGrace. The signals willTerminate sends would shut
/// the games down at once and lose what they hadn't written.
extension Library {
    /// The app's library, for its delegate.
    static weak var launched: Library?

    /// NSApplicationDelegate's applicationShouldTerminate.
    func quitGamesFirst() -> NSApplication.TerminateReply {
        // a game Stop already asked counts: it's on its way out
        let quitting = jobs.values.filter { $0.isQuitting || $0.askToQuit() }
        guard !quitting.isEmpty else { return .terminateNow }
        Task {
            // past the grace, Stop's signals have been sent; willTerminate's take care of what's left
            let deadline = Date.now.addingTimeInterval(Job.quitGrace + 1)
            while quitting.contains(where: { $0.status == .running }), Date.now < deadline {
                try? await Task.sleep(for: .milliseconds(200))
            }
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

/// The app's delegate, for the one thing SwiftUI's App has no hook for: waiting before it quits.
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Library.launched?.quitGamesFirst() ?? .terminateNow
    }
}
