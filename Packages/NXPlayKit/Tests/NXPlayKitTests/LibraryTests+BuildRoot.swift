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
