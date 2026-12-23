import Foundation
import Testing

@testable import NXPlayKit

/// Play's choice between NX Play's save and the Mac app's own (issue #8).
@MainActor @Suite final class AppSaveTests {
    let base: URL
    let home: URL
    static let id = "0100000000FA0000"
    private var suites: [String] = []

    init() {
        base = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-appsave-\(UUID().uuidString)", directoryHint: .isDirectory)
        home = base.appending(path: "home", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: base)
        suites.forEach(removeTestDefaults)
    }

    private func write(_ url: URL, _ data: Data = Data([1]), modified: Date = .now) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
    }

    private var support: URL {
        home.appending(path: "Library/Application Support/nxnative/\(Self.id)")
    }

    /// A built game with a Mac app; `nxplay`/`app`: when each save was last written, nil for none.
    private func game(nxplay: Date?, app: Date?, env: String? = nil) throws -> Game {
        let folder = base.appending(path: "games/Fake", directoryHint: .isDirectory)
        try write(folder.appending(path: "Fake [\(Self.id)][v0].nsp"))
        let host = folder.appending(path: "Fake.app/Contents/MacOS/dmhost")
        try write(host)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: host.path)
        try write(folder.appending(path: "\(Self.id)_build/start_mac.sh"))
        try write(folder.appending(path: "\(Self.id)_build/tools/dmhost"))
        if let nxplay { try write(folder.appending(path: "\(Self.id)_build/run/save/a.bin"), modified: nxplay) }
        if let app { try write(support.appending(path: "save/a.bin"), Data([2]), modified: app) }
        if let env { try write(support.appending(path: "env.txt"), Data(env.utf8)) }
        let game = try #require(GameScanner.game(at: folder))
        #expect(game.macAppURL != nil)
        return game
    }

    @Test func asksWhenTheAppsOwnSaveDiffers() throws {
        let old = Date.now.addingTimeInterval(-86400)
        let save = try #require(AppSave(game: try game(nxplay: old, app: .now), home: home))
        #expect(save.differs)
        #expect(save.appIsNewer)
        #expect(save.usesApp(.app) && save.usesApp(.newer) && !save.usesApp(.nxplay))
    }

    @Test func theDeviceSaveCountsToo() throws {
        let now = Date.now
        let game = try game(nxplay: now, app: now)
        #expect(AppSave(game: game, home: home)?.differs == false)
        try write(support.appending(path: "save_device/d.bin"))
        #expect(AppSave(game: game, home: home)?.differs == true)
    }

    /// nxnative's local users 2 to 8 save beside the first, and their registry too (PR #2846).
    @Test func theOtherUsersSavesCountToo() throws {
        let now = Date.now
        let game = try game(nxplay: now, app: now)
        try write(support.appending(path: "save_user2/b.bin"))
        let save = try #require(AppSave(game: game, home: home))
        #expect(save.differs && save.comparison.rows.map(\.path).contains("_user2/b.bin"))
        try write(support.appending(path: "save.users"))
        #expect(AppSave(game: game, home: home)?.comparison.rows.map(\.path).contains(".users") == true)
        #expect(SaveSet.files(support.appending(path: "save_user9")).isEmpty)  // no such user: not a save
    }

    @Test func nothingToChooseWithoutTheAppsOwnSave() throws {
        #expect(AppSave(game: try game(nxplay: .now, app: nil), home: home) == nil)
    }

    @Test func nothingToChooseWhenTheAppSharesNXPlaysSave() throws {
        let shared = try game(nxplay: .now, app: .now, env: "\(AppSave.mark)\nDM_SAVE=/x\n")
        #expect(AppSave(game: shared, home: home) == nil)
    }

    @Test func nothingToChooseWhenThePlayerSetTheAppsSave() throws {
        let own = try game(nxplay: .now, app: .now, env: "DM_SAVE=/elsewhere\n")
        #expect(AppSave(game: own, home: home) == nil)
    }

    @Test func anEmptyNXPlaySaveMakesTheAppsNewer() throws {
        let save = try #require(AppSave(game: try game(nxplay: nil, app: .now), home: home))
        #expect(save.differs && save.appIsNewer)
    }

    /// The app moved to Applications, or built into another folder.
    private func withoutApp(_ game: Game) throws -> Game {
        try FileManager.default.removeItem(at: try #require(game.macAppURL))
        let game = try #require(GameScanner.game(at: game.folder))
        #expect(game.macAppURL == nil)
        return game
    }

    @Test func asksForTheNewerSaveOfAnAppOutOfSight() throws {
        let old = Date.now.addingTimeInterval(-86400)
        let game = try withoutApp(try game(nxplay: old, app: .now))
        #expect(AppSave(game: game, home: home)?.needsChoice == true)
    }

    /// A deleted app's old save doesn't stop every play; an app in the folder asks as before.
    @Test func doesntAskForTheOlderSaveOfAnAppOutOfSight() throws {
        let old = Date.now.addingTimeInterval(-86400)
        let game = try game(nxplay: .now, app: old)
        #expect(AppSave(game: game, home: home)?.needsChoice == true)
        #expect(AppSave(game: try withoutApp(game), home: home)?.needsChoice == false)
    }

    /// Files with no build beside them; `name`: the package's, without its extension.
    private func unbuilt(_ name: String) throws -> Game {
        let folder = base.appending(path: "games/Unbuilt", directoryHint: .isDirectory)
        try write(folder.appending(path: "\(name).nsp"))
        try write(support.appending(path: "save/a.bin"))
        let game = try #require(GameScanner.game(at: folder))
        #expect(game.titleID == nil)
        return game
    }

    @Test func findsAnUnbuiltGamesSaveByItsFilesName() throws {
        let save = try #require(AppSave(game: try unbuilt("Fake [\(Self.id)][v0]"), home: home))
        #expect(save.titleID == Self.id && save.needsChoice)
    }

    @Test func findsAnUnbuiltGamesSaveByNxnativesLastBuild() throws {
        let game = try unbuilt("Fake")
        #expect(AppSave(game: game, home: home) == nil)
        let record = support.appending(path: "last_build.json")
        try write(record, try JSONEncoder().encode(["inputPath": game.folder.path]))
        #expect(AppSave(game: game, home: home)?.titleID == Self.id)
        try write(record, try JSONEncoder().encode(["inputPath": game.folder.appending(path: "Fake.nsp").path]))
        #expect(AppSave(game: game, home: home)?.titleID == Self.id)
        try write(record, try JSONEncoder().encode(["inputPath": "/elsewhere"]))
        #expect(AppSave(game: game, home: home) == nil)
    }

    /// "Don't ask again" before the first build, when the game has no title ID of its own yet.
    @Test func remembersTheChoiceForAnUnbuiltGame() throws {
        let game = try unbuilt("Fake [\(Self.id)][v0]")
        let library = library()
        library.nxnativePath = base.appending(path: "none").path  // nothing to play with: only the answer counts
        var question = SaveQuestion(game: game, appSave: try #require(AppSave(game: game, home: home)))
        question.remember = true
        library.saveQuestion = question
        library.answerSaveQuestion(.app)
        #expect(library.saveChoices[Self.id] == .app)
    }

    private func library() -> Library {
        let suite = testDefaultsName()
        suites.append(suite)
        return Library(defaults: UserDefaults(suiteName: suite)!, isScreenshot: true)
    }

    @Test func aKeptChoiceIsRememberedAndForgotten() throws {
        let game = try game(nxplay: .now, app: .now)
        let library = library()
        library.saveChoices[Self.id] = .app
        #expect(library.saveChoice(for: game) == .app)
        library.forgetSaveChoice(for: game)
        #expect(library.saveChoice(for: game) == nil)
    }

    @Test func theControllerMovesThroughTheRowsAndCancels() throws {
        let game = try game(nxplay: .distantPast, app: .now)
        let library = library()
        library.saveQuestion = SaveQuestion(
            game: game, appSave: try #require(AppSave(game: game, home: home)))
        #expect(library.saveQuestion?.focus == .newer)
        library.handle(.down)
        library.handle(.confirm)
        #expect(library.saveQuestion?.remember == true)
        library.handle(.up)
        library.handle(.up)
        #expect(library.saveQuestion?.focus == .app)
        library.handle(.back)
        #expect(library.saveQuestion == nil)
        #expect(library.saveChoice(for: game) == nil)
    }

    /// Don't Play is the last row, so the controller reaches it without knowing B (issue #9).
    @Test func theLastRowDoesntPlay() throws {
        let game = try game(nxplay: .distantPast, app: .now)
        let library = library()
        library.saveQuestion = SaveQuestion(
            game: game, appSave: try #require(AppSave(game: game, home: home)))
        for _ in 0..<5 { library.handle(.down) }
        #expect(library.saveQuestion?.focus == .cancel)
        library.handle(.confirm)
        #expect(library.saveQuestion == nil)
        #expect(library.jobs.isEmpty)
    }
}
