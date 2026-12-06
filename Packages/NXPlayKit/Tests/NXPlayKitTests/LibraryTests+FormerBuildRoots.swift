import Foundation
import Testing

@testable import NXPlayKit

/// Changing the build folder keeps the old one's builds in the library until they move (Library+FormerBuildRoots).
extension LibraryTests {
    @Test func aChangedBuildFolderKeepsItsBuildsUntilTheyMove() throws {
        let top = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-former-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: top) }
        let fm = FileManager.default
        let games = top.appending(path: "Games", directoryHint: .isDirectory)
        let old = top.appending(path: "Old", directoryHint: .isDirectory)
        let new = top.appending(path: "New", directoryHint: .isDirectory)
        let typo = top.appending(path: "Ne", directoryHint: .isDirectory)
        let folder = games.appending(path: "Game", directoryHint: .isDirectory)
        for f in [folder, old, new] { try fm.createDirectory(at: f, withIntermediateDirectories: true) }
        try Data().write(to: folder.appending(path: "Game.nsp"))
        let build = old.appending(path: "0100000000001000_build", directoryHint: .isDirectory)
        try fm.createDirectory(at: build.appending(path: "tools"), withIntermediateDirectories: true)
        try Data().write(to: build.appending(path: "start_mac.sh"))
        try Data().write(to: build.appending(path: "tools/dmhost"))
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: build.appending(path: "tools/dmhost").path)
        try (folder.path + "\n").write(to: build.appending(path: BuildRoot.gameLink), atomically: true, encoding: .utf8)

        let library = library()
        library.roots = [games]
        library.buildRootPath = old.path
        library.settleBuildRoot()
        #expect(library.formerBuildRootPaths.isEmpty)
        // typed a letter at a time: only the settled change counts, and a folder without builds is no former one
        library.buildRootPath = typo.path
        library.buildRootPath = new.path
        library.settleBuildRoot()
        #expect(library.formerBuildRootPaths == [old.path])
        library.refresh()
        let game = try #require(library.games.first)
        #expect(game.buildFolder?.resolvingSymlinksInPath() == build.resolvingSymlinksInPath())
        #expect(library.gamesWithBuilds(in: old.path).count == 1)
        #expect(library.canMoveBuild(game))
        #expect(library.gamesWithBuildsBeside.isEmpty)
        #expect(library.formerBuildRootsEnvironment == old.path)

        // back to it: no former one any more
        library.buildRootPath = old.path
        library.settleBuildRoot()
        #expect(library.formerBuildRootPaths.isEmpty)

        // cleared, then the build moved away: the folder leaves the list
        library.buildRootPath = ""
        library.settleBuildRoot()
        #expect(library.formerBuildRootPaths == [old.path])
        try fm.moveItem(at: build, to: folder.appending(path: "0100000000001000_build"))
        library.refresh()
        #expect(library.formerBuildRootPaths.isEmpty)
    }
}
