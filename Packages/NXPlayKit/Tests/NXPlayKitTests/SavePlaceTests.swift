import Foundation
import Testing

@testable import NXPlayKit

/// Settings › Saves › Save folder (issue #47): where a game's save is, and how it gets there.
@MainActor @Suite final class SavePlaceTests {
    static let id = "01000000000AB000"
    private let base: URL
    private let suite = testDefaultsName()
    private let fm = FileManager.default

    init() throws {
        base = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-place-\(UUID().uuidString)", directoryHint: .isDirectory
        ).resolvingSymlinksInPath()
        for folder in ["saves", "other"] { try fm.createDirectory(at: base.appending(path: folder), withIntermediateDirectories: true) }
    }

    deinit {
        try? FileManager.default.removeItem(at: base)
        removeTestDefaults(suite)
    }

    private func write(_ path: String, _ text: String = "x", saved: Date = .now) throws {
        let url = base.appending(path: path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        try fm.setAttributes([.modificationDate: saved], ofItemAtPath: url.path)
    }

    private func read(_ path: String) -> String? { try? String(contentsOf: base.appending(path: path), encoding: .utf8) }

    private let build = "games/Fake/\(id)_build"

    private func game() throws -> Game {
        try write("games/Fake/Fake [\(Self.id)][v0].nsp")
        try write("\(build)/start_mac.sh")
        try write("\(build)/tools/dmhost")
        return try #require(GameScanner.game(at: base.appending(path: "games/Fake", directoryHint: .isDirectory)))
    }

    /// `clones`: whether the build's drive can keep a save.
    private func library(clones: Bool = false, folder: String? = "saves") -> Library {
        let library = Library(defaults: UserDefaults(suiteName: suite)!)
        // never the real nxplay
        library.nxnativePath = base.appending(path: "none").path
        library.saveFolderPath = folder.map { base.appending(path: $0).path } ?? ""
        library.driveClones = { _ in clones }
        return library
    }

    /// Whether the play went on, once any copy is done.
    private func settle(_ library: Library, _ game: Game) async throws -> Bool {
        var went = false
        library.settleSavePlace(game) { went = true }
        for _ in 0..<200 where library.checkingCloudSaves.contains(game.id) { try await Task.sleep(for: .milliseconds(10)) }
        return went
    }

    @Test func onlyABuildThatCantKeepSavesUsesIt() throws {
        let game = try game()
        #expect(library(clones: true).saveRoot(for: game) == nil)
        #expect(library(folder: nil).saveRoot(for: game) == nil)
        #expect(library().saveRoot(for: game)?.path == base.appending(path: "saves").path)
        // until a play moves it, the save is the build's
        #expect(library().save(of: game) == game.buildFolder?.appending(path: "run/save", directoryHint: .isDirectory))
    }

    @Test func aPlayCopiesTheSaveAndAllThatGoesWithIt() async throws {
        let game = try game(), library = library()
        let old = Date(timeIntervalSince1970: 1_790_000_000)
        try write("\(build)/run/save/a.bin", "progress", saved: old)
        try write("\(build)/run/save_device/d", "device")
        try write("\(build)/run/save_user2/u", "two")
        try write("\(build)/run/save.users", "users")
        try write("\(build)/run/save.size", "1 0")
        try write("\(build)/run/save.sync", "base")
        try write("\(build)/run/save-backups/old/a", "backup")
        #expect(try await settle(library, game))

        let to = "saves/\(Self.id)"
        #expect(read("\(to)/save/a.bin") == "progress" && read("\(to)/save_device/d") == "device")
        #expect(read("\(to)/save_user2/u") == "two" && read("\(to)/save.users") == "users")
        #expect(read("\(to)/save.size") == "1 0" && read("\(to)/save.sync") == "base")
        #expect(read("\(build)/run/save/a.bin") == "progress")  // the build keeps its own
        #expect(!fm.fileExists(atPath: base.appending(path: "\(to)/save-backups").path))
        #expect(try fm.contentsOfDirectory(atPath: base.appending(path: to).path).allSatisfy { !$0.hasPrefix(".nxplay") })
        let date = try fm.attributesOfItem(atPath: base.appending(path: "\(to)/save/a.bin").path)[.modificationDate]
        #expect(date as? Date == old)
        #expect(library.save(of: game)?.path == base.appending(path: "\(to)/save").path)

        // from then on it plays there, its old save in the build or not, and wherever the build goes
        try write("\(to)/save/a.bin", "further")
        #expect(try await settle(library, game))
        #expect(library.savePlaceQuestion == nil && read("\(to)/save/a.bin") == "further")
        library.driveClones = { _ in true }
        #expect(library.saveRoot(for: game) != nil)
    }

    @Test func asksWhenBothPlacesHaveOne() async throws {
        let game = try game(), library = library()
        try write("\(build)/run/save/a.bin", "build", saved: .now)
        try write("saves/\(Self.id)/save/a.bin", "folder", saved: .now.addingTimeInterval(-3600))
        try write("saves/\(Self.id)/save.sync", "base")
        #expect(try await settle(library, game) == false)
        let question = try #require(library.savePlaceQuestion)
        #expect(question.oldIsNewer && question.focus == .old)
        #expect(library.playedSaveRoot(of: game) == nil)

        library.answerSavePlaceQuestion(nil)  // doesn't play: asked again
        #expect(library.savePlaceQuestion == nil)
        #expect(try await settle(library, game) == false && library.savePlaceQuestion != nil)

        library.answerSavePlaceQuestion(.old)
        for _ in 0..<200 where library.checkingCloudSaves.contains(game.id) { try await Task.sleep(for: .milliseconds(10)) }
        #expect(read("saves/\(Self.id)/save/a.bin") == "build")
        #expect(read("saves/\(Self.id)/save.sync") == nil)  // the replaced save's record went with it
        let backups = try fm.contentsOfDirectory(atPath: base.appending(path: "saves/\(Self.id)/save-backups").path)
        #expect(backups.count == 1)
        #expect(read("saves/\(Self.id)/save-backups/\(backups[0])/save/a.bin") == "folder")
        #expect(read("saves/\(Self.id)/save-backups/\(backups[0])/save.sync") == "base")
    }

    @Test func theNewPlacesSaveStaysWhenChosen() async throws {
        let game = try game(), library = library()
        try write("\(build)/run/save/a.bin", "build")
        try write("saves/\(Self.id)/save/a.bin", "folders", saved: .now.addingTimeInterval(-3600))
        #expect(try await settle(library, game) == false)
        library.answerSavePlaceQuestion(.new)
        #expect(read("saves/\(Self.id)/save/a.bin") == "folders" && read("\(build)/run/save/a.bin") == "build")
        #expect(library.playedSaveRoot(of: game) == base.appending(path: "saves").path)
    }

    @Test func anotherFolderOrNoneTakesTheSaveAlong() async throws {
        let game = try game(), library = library()
        try write("\(build)/run/save/a.bin", "1")
        #expect(try await settle(library, game))
        try write("saves/\(Self.id)/save/a.bin", "22", saved: .now.addingTimeInterval(60))
        library.saveFolderPath = base.appending(path: "other").path
        #expect(try await settle(library, game))
        #expect(read("other/\(Self.id)/save/a.bin") == "22")

        // none: the build still has the save from before, so it's asked
        library.saveFolderPath = ""
        #expect(try await settle(library, game) == false)
        #expect(library.savePlaceQuestion?.oldIsNewer == true)
        library.savePlaceQuestion = nil
    }

    @Test func aFolderThatIsntThereStopsThePlay() async throws {
        let game = try game(), library = library(folder: "gone")
        try write("\(build)/run/save/a.bin")
        #expect(try await settle(library, game) == false)
        #expect(library.problem?.contains("isn\u{2019}t there") == true)

        // the one it last saved in: said once, then the play goes on without it
        library.problem = nil
        library.saveFolderPath = base.appending(path: "saves").path
        library.savePlaces[Self.id] = base.appending(path: "gone").path
        #expect(try await settle(library, game) == false)
        #expect(library.problem?.contains("press Play again") == true)
        #expect(try await settle(library, game))
    }

    @Test func aCopyThatFailsLeavesBothSaves() throws {
        try write("from/save/a", "new")
        try write("to/save/a", "old")
        // save-backups can't be made: a file has its name
        try write("to/save-backups", "file")
        #expect(throws: (any Error).self) {
            try SavePlace.copy(base.appending(path: "from/save"), to: base.appending(path: "to/save"))
        }
        #expect(read("to/save/a") == "old" && read("from/save/a") == "new")
    }

    @Test func removingTheGameTakesItsSavesThereOnlyWhenAsked() throws {
        let game = try game()
        try write("saves/\(Self.id)/save/a.bin")
        try write("saves/0100000000001000/save/a.bin")
        let save = base.appending(path: "saves/\(Self.id)/save", directoryHint: .isDirectory)
        #expect(GameSizes.measure(game, save: save, cache: nil).parts.contains { $0.kind == .saves })
        #expect(GameRemoval(game: game, removesSaves: false, save: save, home: base).perform().isEmpty)
        #expect(read("saves/\(Self.id)/save/a.bin") == "x")
        #expect(GameRemoval(game: game, removesSaves: true, save: save, home: base).perform().isEmpty)
        #expect(!fm.fileExists(atPath: base.appending(path: "saves/\(Self.id)").path))
        #expect(read("saves/0100000000001000/save/a.bin") == "x")
    }
}
