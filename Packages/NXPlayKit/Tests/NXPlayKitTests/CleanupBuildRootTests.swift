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
    }
}
