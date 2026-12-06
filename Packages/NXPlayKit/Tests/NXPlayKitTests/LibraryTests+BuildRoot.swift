import Foundation
import Testing

@testable import NXPlayKit

/// The folder for new builds can't be where the games are: its builds would show as games.
extension LibraryTests {
    @Test func theBuildFolderIsNoGamesFolder() throws {
        let top = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-buildroot-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: top) }
        let games = top.appending(path: "Games", directoryHint: .isDirectory)
        let builds = top.appending(path: "Builds", directoryHint: .isDirectory)
        for folder in [games, builds, games.appending(path: "Inside")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let library = library()
        library.roots = [games]

        #expect(library.buildRootProblem(builds.path) == nil)
        #expect(library.buildRootProblem(games.path) != nil)
        #expect(library.buildRootProblem(games.appending(path: "Inside").path) != nil)
        #expect(library.buildRootProblem(top.path) != nil)
        #expect(library.buildRootProblem(top.appending(path: "Missing").path) != nil)

        library.buildRootPath = games.path
        #expect(library.buildRoot == nil)  // one that won't do builds beside the games
        library.buildRootPath = builds.path
        #expect(library.buildRoot?.path == builds.path)
    }
}

/// A build folder whose drive is away still goes to nxplay, which then asks for it instead of building a game anew in
/// its game folder; one inside NX Play's own folder never does, as Uninstall deletes that.
extension LibraryTests {
    @Test func aMissingBuildFolderStillGoesToNXPlay() throws {
        let top = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-buildroot-\(UUID().uuidString)", directoryHint: .isDirectory)
        let library = library()
        library.buildRootPath = top.appending(path: "Away").path
        #expect(library.buildRoot == nil)
        #expect(library.buildRootSet?.lastPathComponent == "Away")
        #expect(library.buildRootIsMissing)
        #expect(library.buildRootProblem(library.buildRootPath)?.contains("connected") == true)

        let home = top.appending(path: "NX Play", directoryHint: .isDirectory)
        #expect(library.buildRootConflict(home.appending(path: "Builds").path, appHome: home) != nil)
        #expect(library.buildRootConflict(top.appending(path: "Builds").path, appHome: home) == nil)
    }
}

/// A paired Mac's build stands in for this Mac's only where both build into the game folder they share; a build
/// another Mac asked for goes there, and an older host's job, saying nothing, did too.
extension LibraryTests {
    @Test func onlyBuildsIntoTheSharedGameFolderStandForEachOther() throws {
        let top = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-buildroot-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: top) }
        let folder = top.appending(path: "Games/Game", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data().write(to: folder.appending(path: "Game.nsp"))
        let game = try #require(GameScanner.game(at: folder))
        let library = library()
        #expect(library.buildsIntoGameFolder(game))
        try FileManager.default.createDirectory(at: top.appending(path: "Builds"), withIntermediateDirectories: true)
        library.buildRootPath = top.appending(path: "Builds").path
        #expect(!library.buildsIntoGameFolder(game))
        #expect(library.buildsIntoGameFolder([:], game))

        let old = #"{"id":"\#(UUID())","kind":"extract","status":{"running":{}},"warnings":[],"gameStarted":false,"logTotal":0,"logFrom":0,"log":[]}"#
        #expect(try JSONDecoder().decode(RemoteJob.self, from: Data(old.utf8)).intoGameFolder == nil)
    }
}
