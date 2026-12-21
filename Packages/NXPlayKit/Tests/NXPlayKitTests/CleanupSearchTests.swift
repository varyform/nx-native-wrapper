import Foundation
import Testing

@testable import NXPlayKit

/// Free Up Space's search, and what a game keeps of its deleted build.
@MainActor @Suite struct CleanupSearchTests {
    let root = FileManager.default.temporaryDirectory.appending(
        path: "nxplay-cleanup-search-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() throws {
        try game("Alpha [NSZ]", id: "0100000000010000", title: "Alpha Quest")
        try game("Beta", id: "0100000000020000", title: "Beta Racer")
    }

    private func game(_ folder: String, id: String, title: String) throws {
        let build = "\(folder)/\(id)_build"
        try write("\(folder)/game.nsp")
        try write("\(build)/extract/v0/icon.jpg", Data("old".utf8))
        try write("\(build)/extract/v65536/icon.jpg", Data(title.utf8))
        try write("\(build)/extract/v65536/control.nacp", NACPTests.nacp(title: title, version: "2.1.0"))
        try write("\(build)/start_mac.sh")
        try write("\(build)/tools/dmhost")
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: root.appending(path: "\(build)/tools/dmhost").path)
        try write("\(build)/nxplay-times", Data("rebuild 14\n".utf8))
    }

    private func write(_ path: String, _ data: Data = Data([1])) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    private func scanned() async -> Cleanup {
        let cleanup = Cleanup()
        await cleanup.scan(games: GameScanner.scan(roots: [root]), busy: [])
        return cleanup
    }

    @Test func aKindSelectsOnlyTheGamesTheSearchShows() async {
        let cleanup = await scanned()
        cleanup.search = " alpha "
        #expect(cleanup.shownGroups.map(\.game.name) == ["Alpha Quest"])
        #expect(cleanup.files(.builds).count == 1)
        cleanup.toggle(.builds)
        #expect(cleanup.selectedFiles.map(\.url.lastPathComponent) == ["0100000000010000_build"])
        #expect(cleanup.hiddenSelection.isEmpty)

        // still picked, and said so, once the search moves on
        cleanup.search = "0100000000020000"
        #expect(cleanup.shownGroups.map(\.game.name) == ["Beta Racer"])
        #expect(cleanup.isSelected(.builds) == false)
        #expect(cleanup.hiddenSelection.count == 1 && cleanup.selection.count == 1)

        cleanup.search = "nothing"
        #expect(cleanup.shownGroups.isEmpty && cleanup.files(.builds).isEmpty)
        cleanup.search = "  "
        #expect(cleanup.shownGroups.count == 2 && cleanup.hiddenSelection.isEmpty)
        #expect(cleanup.isSelected(.builds) == nil)
    }

    @Test func aGameKeepsItsNameAndIconWithoutItsBuild() async throws {
        let cleanup = await scanned()
        cleanup.search = "alpha"
        cleanup.toggle(.builds)
        cleanup.confirmation = Cleanup.phrase
        await cleanup.delete()

        let folder = root.appending(path: "Alpha [NSZ]")
        let build = folder.appending(path: "0100000000010000_build")
        #expect(!FileManager.default.fileExists(atPath: build.appending(path: "extract").path))
        #expect(!FileManager.default.fileExists(atPath: build.appending(path: "start_mac.sh").path))
        #expect(FileManager.default.fileExists(atPath: build.appending(path: "nxplay-times").path))
        let game = try #require(GameScanner.game(at: folder))
        #expect(game.state == .notExtracted && game.canExtract)
        #expect(game.name == "Alpha Quest" && game.version == "2.1.0" && game.titleID == "0100000000010000")
        #expect(try Data(contentsOf: #require(game.iconURL)) == Data("Alpha Quest".utf8))  // the newest version's
        // nothing left to list or delete but the game files
        #expect(CleanupScanner.groups(games: [game]).first?.files.map(\.role) == [.original])

        // built again, its build's own count
        try write(
            "Alpha [NSZ]/0100000000010000_build/extract/v131072/control.nacp",
            NACPTests.nacp(title: "Alpha Quest", version: "3.0.0"))
        #expect(GameScanner.game(at: folder)?.version == "3.0.0")

        // no game once its files go too
        try FileManager.default.removeItem(at: build.appending(path: "extract"))
        try FileManager.default.removeItem(at: folder.appending(path: "game.nsp"))
        #expect(GameScanner.game(at: folder) == nil)
    }
}
