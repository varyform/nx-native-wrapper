import Foundation
import Testing

@testable import NXPlayKit

/// Coming back to the app reads the games in the background (Library+Reload.swift).
extension GameSettingsTests {
    private func writeList(_ json: String, for game: Game) throws {
        let build = try #require(game.buildFolder)
        try Data(json.utf8).write(to: build.appending(path: LauncherSettings.fileName))
    }

    private func listWithPressToJoin() -> String {
        let row = #"{"env": "DM_PAD_PRESS_TO_JOIN", "kind": "toggle", "section": "Controls", "label": "Press a button to join", "note": "", "default": "0", "on": "1", "off": "0", "level": "basic"},"#
        return Self.json.replacingOccurrences(
            of: #"{"env": "DM_RUMBLE", "#, with: row + "\n " + #"{"env": "DM_RUMBLE", "#)
    }

    /// Up to two seconds for the background read to land.
    private func until(_ done: () -> Bool) async throws {
        for _ in 0..<100 where !done() { try await Task.sleep(for: .milliseconds(20)) }
    }

    @Test func aBackgroundReadShowsARewrittenList() async throws {
        let (library, game, _) = try library()
        #expect(!library.offersPressToJoin)
        try writeList(listWithPressToJoin(), for: game)
        library.refreshInBackground()
        try await until { library.offersPressToJoin }
        #expect(library.offersPressToJoin)
    }

    /// A read the background started earlier mustn't put back what a later refresh() replaced.
    @Test func aLaterRefreshWinsOverABackgroundRead() async throws {
        let (library, game, _) = try library()
        library.refreshInBackground()
        try writeList(listWithPressToJoin(), for: game)
        library.refresh()
        #expect(library.offersPressToJoin)
        try await Task.sleep(for: .milliseconds(300))
        #expect(library.offersPressToJoin)
    }
}
