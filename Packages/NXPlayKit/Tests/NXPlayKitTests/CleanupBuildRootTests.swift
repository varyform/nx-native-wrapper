import Foundation
import Testing

@testable import NXPlayKit

/// Free Up Space lists what a game has in the build folder (BuildRoot): its build, and its Mac app and IPA beside it.
@Suite struct CleanupBuildRootTests {
    @Test func listsTheBuildAppAndIPAInTheBuildFolder() throws {
        let base = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-cleanup-root-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: base) }
        let games = base.appending(path: "games", directoryHint: .isDirectory)
        let builds = base.appending(path: "builds", directoryHint: .isDirectory)
        let id = "0100000000FA0000"
        let build = builds.appending(path: "\(id)_build", directoryHint: .isDirectory)
        let app = builds.appending(path: "Away.app")
        func write(_ url: URL, executable: Bool = false) throws {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data([1]).write(to: url)
            if executable { try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path) }
        }
        try write(games.appending(path: "Away/Away.nsp"))
        try write(build.appending(path: "extract/v0/icon.jpg"))
        try write(build.appending(path: "start_mac.sh"))
        try write(build.appending(path: "tools/dmhost"), executable: true)
        try (games.appending(path: "Away").path + "\n").write(
            to: build.appending(path: BuildRoot.gameLink), atomically: true, encoding: .utf8)
        try write(app.appending(path: "Contents/MacOS/dmhost"), executable: true)
        try (["DMTitleID": id] as NSDictionary).write(to: app.appending(path: "Contents/Info.plist"))
        // an older one of the same game: listed too, as in the game folder
        let older = builds.appending(path: "Away-provisional.app")
        try write(older.appending(path: "Contents/MacOS/dmhost"), executable: true)
        try (["DMTitleID": id] as NSDictionary).write(to: older.appending(path: "Contents/Info.plist"))
        try write(builds.appending(path: "Away.ipa"))
        try builds.appending(path: "Away.ipa").path.write(
            to: build.appending(path: BuildRoot.ipaLink), atomically: true, encoding: .utf8)

        let game = try #require(GameScanner.scan(roots: [games], buildRoot: builds).first)
        let files = CleanupScanner.files(of: game, busy: false)
        let roles = Dictionary(files.map { ($0.role, $0.url.lastPathComponent) }, uniquingKeysWith: { a, _ in a })
        #expect(roles[.build] == "\(id)_build")
        #expect(roles[.macApp] == "Away.app")
        #expect(roles[.ipa] == "Away.ipa")
        #expect(roles[.original] == "Away.nsp")
        #expect(files.filter { $0.role == .macApp }.count == 2)
    }
}

/// What no game has in the build folder any more, and what still is some game's though not in the library.
extension CleanupBuildRootTests {
    @Test func listsWhatNoGameHasInTheBuildFolder() throws {
        let base = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-orphans-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: base) }
        let fm = FileManager.default
        let games = base.appending(path: "games", directoryHint: .isDirectory)
        let builds = base.appending(path: "builds", directoryHint: .isDirectory)
        func write(_ url: URL) throws {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data([1]).write(to: url)
        }
        func build(_ id: String, names game: URL?) throws -> URL {
            let b = builds.appending(path: "\(id)_build", directoryHint: .isDirectory)
            try write(b.appending(path: "extract/v0/icon.jpg"))
            try write(b.appending(path: "run/save/progress.bin"))
            if let game {
                try (game.path + "\n").write(to: b.appending(path: BuildRoot.gameLink), atomically: true, encoding: .utf8)
            }
            return b
        }
        func app(_ name: String, _ id: String) throws {
            let a = builds.appending(path: name)
            try write(a.appending(path: "Contents/MacOS/dmhost"))
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: a.appending(path: "Contents/MacOS/dmhost").path)
            try (["DMTitleID": id] as NSDictionary).write(to: a.appending(path: "Contents/Info.plist"))
        }
        try write(games.appending(path: "Live/Live.nsp"))
        _ = try build("0100000000000A00", names: games.appending(path: "Live"))
        try app("Live.app", "0100000000000A00")
        let gone = try build("0100000000000B00", names: games.appending(path: "Gone"))
        try app("Gone.app", "0100000000000B00")
        try write(builds.appending(path: "0100000000000B00_survey/survey.md"))
        try write(builds.appending(path: "0100000000000A00_survey/survey.md"))
        _ = try build("0100000000000C00", names: nil)  // a first build stopped before it was named
        _ = try build("0100000000000D00", names: base.appending(path: "Unplugged/Games/Away"))  // drive away
        try fm.createDirectory(at: base.appending(path: "elsewhere/Other"), withIntermediateDirectories: true)
        _ = try build("0100000000000E00", names: base.appending(path: "elsewhere/Other"))  // not in Settings
        try write(builds.appending(path: "Stray.ipa"))
        try write(builds.appending(path: "0100000000000F00_build.moving/extract/x"))

        let library = GameScanner.scan(roots: [games], buildRoot: builds)
        let found = CleanupScanner.orphans(in: [builds], games: library, busy: false)
        let names = Set(found.map(\.url.lastPathComponent))
        #expect(
            names == [
                "0100000000000B00_build", "Gone.app", "0100000000000B00_survey", "0100000000000C00_build",
                "Stray.ipa", "0100000000000F00_build.moving",
            ])
        #expect(CleanupScanner.orphans(in: [builds], games: library, busy: true).allSatisfy { $0.blocked != nil })

        // a build goes as a game's does: its saves stay, with the file naming its game
        let contents = Set(CleanupScanner.buildContents(gone).map(\.lastPathComponent))
        #expect(contents.contains("extract") && !contents.contains(BuildRoot.gameLink) && !contents.contains("run"))
    }
}
