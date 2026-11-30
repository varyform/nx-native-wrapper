import Foundation
import Testing

@testable import NXPlayKit

/// Move to Trash in Game Settings' mods. The tests remove the folder themselves: the real Trash would fill up.
extension GameModsTests {
    @MainActor @Test func aModMovedToTheTrashLeavesTheOrderFile() async throws {
        let library = Self.library()
        let game = game
        try mod("a", ["x"])
        try mod("b", ["x"])
        try mod("c", ["x"])
        try Data("on\tc\noff\tb\non\ta\n".utf8).write(to: mods.appending(path: "order.txt"))
        await library.loadMods(for: game)

        var removed: [String] = []
        try library.trashMod("b", for: game) { url in
            removed.append(url.lastPathComponent)
            try FileManager.default.removeItem(at: url)
        }
        #expect(removed == ["b"])
        #expect(library.gameMods[game.id]?.map(\.name) == ["c", "a"])
        #expect(GameMods.order(in: mods).map(\.name) == ["c", "a"])

        // a folder of the same name added later is a new mod, not the trashed one back in its place and off
        try mod("b", ["x"])
        let scanned = GameMods.scan(mods, titleID: Self.id)
        #expect(scanned.map(\.name) == ["c", "a", "b"] && scanned.last?.isOn == true)
    }

    @MainActor @Test func aModThatCantGoToTheTrashStays() async throws {
        let library = Self.library()
        let game = game
        try mod("a", ["x"])
        try mod("b", ["x"])
        try Data("off\ta\non\tb\n".utf8).write(to: mods.appending(path: "order.txt"))
        await library.loadMods(for: game)

        #expect(throws: CocoaError.self) {
            try library.trashMod("a", for: game) { _ in throw CocoaError(.featureUnsupported) }
        }
        #expect(GameScanner.isDirectory(mods.appending(path: "a")))
        #expect(library.gameMods[game.id]?.map(\.name) == ["a", "b"])
        #expect(GameMods.order(in: mods).map(\.name) == ["a", "b"])
    }

    @MainActor @Test func aModThatsOnStaysWhileTheGameIsBusy() async throws {
        let library = Self.library()
        let game = game
        try mod("on", ["x"])
        try mod("off", ["x"])
        try Data("on\ton\noff\toff\n".utf8).write(to: mods.appending(path: "order.txt"))
        await library.loadMods(for: game)
        let job = Job(
            kind: .play, game: game,
            command: NXPlayCommand(script: URL(filePath: "/usr/bin/true"), arguments: [], environment: [:]))
        job.showScreenshot(["playing"], status: .running)
        library.jobs[game.id] = job

        let found = try #require(library.gameMods[game.id])
        #expect(!library.canTrashMod(found[0], for: game) && library.canTrashMod(found[1], for: game))
        var removed: [String] = []
        try library.trashMod("on", for: game) { removed.append($0.lastPathComponent) }
        try library.trashMod("off", for: game) { removed.append($0.lastPathComponent) }
        #expect(removed == ["off"])
        #expect(library.gameMods[game.id]?.map(\.name) == ["on"])

        library.jobs[game.id] = nil
        #expect(library.canTrashMod(found[0], for: game))
    }

    @MainActor static func library() -> Library {
        Library(defaults: UserDefaults(suiteName: "nxplay-mods-\(UUID().uuidString)")!, isScreenshot: true)
    }
}
