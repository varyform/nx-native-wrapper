import Foundation
import Testing

@testable import NXPlayKit

/// Builds in the folder for new builds join the games they name (BuildRoot), with their Mac apps and IPAs.
extension GameScannerTests {
    @Test func aBuildInTheBuildFolderJoinsTheGameItNames() throws {
        try touch(root.appending(path: "Games/Metroid/Metroid Dread.nsp"))
        try touch(root.appending(path: "Games/Zelda/Zelda.nsp"))
        let games = root.appending(path: "Games", directoryHint: .isDirectory)
        let builds = root.appending(path: "Builds", directoryHint: .isDirectory)
        let build = try self.build(game: "Builds", titleID: "010093801237C000", versions: [0])
        try touch(build.appending(path: "start_mac.sh"))
        try touch(build.appending(path: "tools/dmhost"), executable: true)
        // nxplay writes the game folder as it was given: here through a link to the games
        let link = root.appending(path: "Linked")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: games)
        try (link.path + "/Metroid\n").write(
            to: build.appending(path: BuildRoot.gameLink), atomically: true, encoding: .utf8)
        // its Mac app and IPA beside it, and another game's build that names no game here
        let app = builds.appending(path: "Metroid Dread.app")
        try touch(app.appending(path: "Contents/MacOS/dmhost"), executable: true)
        try (["DMTitleID": "010093801237C000"] as NSDictionary).write(to: app.appending(path: "Contents/Info.plist"))
        try touch(builds.appending(path: "Metroid.ipa"))
        try builds.appending(path: "Metroid.ipa").path.write(
            to: build.appending(path: BuildRoot.ipaLink), atomically: true, encoding: .utf8)
        _ = try self.build(game: "Builds", titleID: "01007EF00011E000", versions: [0])

        let found = GameScanner.scan(roots: [games], buildRoot: builds)
        let metroid = try #require(found.first { $0.folder.lastPathComponent == "Metroid" })
        #expect(metroid.state == .ready)
        #expect(metroid.buildFolder?.resolvingSymlinksInPath() == build.resolvingSymlinksInPath())
        #expect(metroid.titleID == "010093801237C000")
        #expect(metroid.macAppURL?.lastPathComponent == "Metroid Dread.app")
        #expect(metroid.ipaURL?.lastPathComponent == "Metroid.ipa")
        let zelda = try #require(found.first { $0.folder.lastPathComponent == "Zelda" })
        #expect(zelda.buildFolder == nil)
        #expect(zelda.state == .notExtracted)

        // without the build folder, the game has no build
        #expect(GameScanner.scan(roots: [games]).first { $0.name == "Metroid" }?.buildFolder == nil)
    }
}

/// A game with a build in both places shows the build folder's, the one nxplay plays, though the other is newer.
extension GameScannerTests {
    @Test func theBuildFolderBuildWinsOverOneBesideTheGame() throws {
        let games = root.appending(path: "Games", directoryHint: .isDirectory)
        let builds = root.appending(path: "Builds", directoryHint: .isDirectory)
        try touch(games.appending(path: "Metroid/Metroid Dread.nsp"))
        let away = try build(game: "Builds", titleID: "010093801237C000", versions: [0])
        try (games.path + "/Metroid\n").write(
            to: away.appending(path: BuildRoot.gameLink), atomically: true, encoding: .utf8)
        let beside = try build(game: "Games/Metroid", titleID: "010093801237C000", versions: [0])
        for b in [away, beside] {
            try touch(b.appending(path: "start_mac.sh"))
            try touch(b.appending(path: "tools/dmhost"), executable: true)
        }
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: away.path)

        let metroid = try #require(GameScanner.scan(roots: [games], buildRoot: builds).first)
        #expect(metroid.buildFolder?.resolvingSymlinksInPath() == away.resolvingSymlinksInPath())
    }
}
