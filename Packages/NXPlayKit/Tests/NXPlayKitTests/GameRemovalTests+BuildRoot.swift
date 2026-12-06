import Foundation
import Testing

@testable import NXPlayKit

/// A game whose build is in the build folder: that build, its Mac app and IPA go too; the saves stay there, with the
/// file naming the game, and the game finds them again when its files come back.
extension GameRemovalTests {
    @Test func removesTheBuildInTheBuildFolderAndKeepsItsSaves() throws {
        let id = Self.id
        let builds = root.deletingLastPathComponent().appending(path: "builds", directoryHint: .isDirectory)
        let build = builds.appending(path: "\(id)_build", directoryHint: .isDirectory)
        let folder = root.appending(path: "Away", directoryHint: .isDirectory)
        try write(root.appending(path: "Away/Away [\(id)][v0].nsp"))
        for path in ["extract/v0/icon.jpg", "start_mac.sh", "run/save/progress.bin", "cheats/x.txt"] {
            try write(build.appending(path: path))
        }
        try (folder.path + "\n").write(to: build.appending(path: BuildRoot.gameLink), atomically: true, encoding: .utf8)
        let app = builds.appending(path: "Away.app")
        try write(app.appending(path: "Contents/MacOS/dmhost"))
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: app.appending(path: "Contents/MacOS/dmhost").path)
        try (["DMTitleID": id] as NSDictionary).write(to: app.appending(path: "Contents/Info.plist"))
        try write(builds.appending(path: "Away.ipa"))
        try builds.appending(path: "Away.ipa").path.write(
            to: build.appending(path: BuildRoot.ipaLink), atomically: true, encoding: .utf8)
        let other = builds.appending(path: "0100000000FB0000_build/start_mac.sh")
        try write(other)

        let game = try #require(GameScanner.scan(roots: [root], buildRoot: builds).first { $0.folder.lastPathComponent == "Away" })
        #expect(game.macAppURL != nil && game.ipaURL != nil)
        let removal = GameRemoval(game: game, removesSaves: false, home: home)
        #expect(removal.perform().isEmpty)

        let fm = FileManager.default
        #expect(!fm.fileExists(atPath: folder.path))
        #expect(!fm.fileExists(atPath: build.appending(path: "extract").path))
        #expect(!fm.fileExists(atPath: app.path))
        #expect(!fm.fileExists(atPath: builds.appending(path: "Away.ipa").path))
        #expect(fm.fileExists(atPath: build.appending(path: "run/save/progress.bin").path))
        #expect(fm.fileExists(atPath: build.appending(path: "cheats/x.txt").path))
        #expect(fm.fileExists(atPath: other.path))

        // the files back: the game plays on from its saves
        try write(root.appending(path: "Away/Away [\(id)][v0].nsp"))
        let back = try #require(GameScanner.scan(roots: [root], buildRoot: builds).first { $0.folder.lastPathComponent == "Away" })
        #expect(back.saveFolder != nil)
    }
}
