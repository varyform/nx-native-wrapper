import Foundation
import Testing

@testable import NXPlayKit

/// Add Mod from Archive… (issue #41). The archives are made by each test with the system's tar, which writes zip and
/// 7z but not rar.
@MainActor @Suite struct ModArchiveTests {
    let root: URL
    let mods: URL
    let suite = testDefaultsName()
    let library: Library
    static let id = "0100F2C0115B6000"

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-archive-\(UUID().uuidString)", directoryHint: .isDirectory)
        mods = root.appending(path: "Game/Mods", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: mods, withIntermediateDirectories: true)
        library = Library(defaults: UserDefaults(suiteName: suite)!, isScreenshot: true)
    }

    var game: Game {
        Game(
            folder: root.appending(path: "Game"), name: "Game", titleID: Self.id, version: nil, languages: [],
            iconURL: nil, buildFolder: nil, ipaURL: nil, xcodeBuildFolder: nil, hasPackages: true, state: .ready)
    }

    /// An archive of these files (each holding its own path), in a format tar writes, with more of its arguments.
    func archive(
        _ name: String, _ files: [String], format: String = "zip", links: [String: String] = [:],
        _ arguments: [String] = []
    ) async throws -> URL {
        let source = root.appending(path: "source-\(UUID().uuidString)", directoryHint: .isDirectory)
        for file in files {
            let url = source.appending(path: file)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(file.utf8).write(to: url)
        }
        for (link, target) in links {
            try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(
                atPath: source.appending(path: link).path, withDestinationPath: target)
        }
        let url = root.appending(path: name)
        let entries = try FileManager.default.contentsOfDirectory(atPath: source.path).sorted()
        let made = await ModArchive.tar(["-cf", url.path, "--format", format, "-C", source.path] + arguments + entries)
        try #require(made.code == 0, "\(made.errors)")
        return url
    }

    /// What the Mods folder holds, hidden files too.
    var contents: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: mods.path)) ?? []).sorted()
    }

    var notice: String? {
        guard case .done(_, let message) = library.modArchives[game.id] else { return nil }
        return message
    }

    func done() {
        removeTestDefaults(suite)
        try? FileManager.default.removeItem(at: root)
    }

    @Test func onlyArchivesAreTakenFromADrop() {
        #expect(ModArchive.isArchive(URL(filePath: "/x/Mod.ZIP")))
        #expect(ModArchive.isArchive(URL(filePath: "/x/Mod.7z")))
        #expect(!ModArchive.isArchive(URL(filePath: "/x/Mod", directoryHint: .isDirectory)))
        #expect(!ModArchive.isArchive(URL(string: "https://example.com/Mod.zip")!))
    }

    @Test func aModAtTheTopTakesTheArchivesName() async throws {
        defer { done() }
        try FileManager.default.createDirectory(at: mods.appending(path: "Old/romfs"), withIntermediateDirectories: true)
        try Data("off\tOld\n".utf8).write(to: mods.appending(path: "order.txt"))
        let url = try await archive("Cool Mod.zip", ["romfs/a.txt", "readme.txt"])

        await library.addMods(fromArchive: url, for: game)
        #expect(library.modArchives[game.id] == nil)  // a single mod just shows up
        #expect(contents == ["Cool Mod", "Old", "order.txt"])  // the unpack folder is gone
        let scanned = GameMods.scan(mods, titleID: Self.id)
        #expect(scanned.map(\.name) == ["Old", "Cool Mod"] && scanned.map(\.isOn) == [false, true])
        #expect(library.gameMods[game.id]?.map(\.name) == ["Old", "Cool Mod"])
        #expect(FileManager.default.fileExists(atPath: mods.appending(path: "Cool Mod/romfs/a.txt").path))
        #expect(FileManager.default.fileExists(atPath: mods.appending(path: "Cool Mod/readme.txt").path))
    }

    @Test func aWrappedModKeepsItsFoldersName() async throws {
        defer { done() }
        let url = try await archive(
            "download.7z", ["Better Text/romfs/a.txt", "Better Text/info.txt", "__MACOSX/Better Text/._info.txt"],
            format: "7zip")

        await library.addMods(fromArchive: url, for: game)
        #expect(contents == ["Better Text", "order.txt"])
        #expect(GameMods.scan(mods, titleID: Self.id).first?.romfs?.lastPathComponent == "romfs")
    }

    @Test func atmospheresLayoutIsAModAtTheTop() async throws {
        defer { done() }
        let url = try await archive("Atmo.zip", ["atmosphere/contents/\(Self.id)/romfs/a.txt"])

        await library.addMods(fromArchive: url, for: game)
        let scanned = GameMods.scan(mods, titleID: Self.id)
        #expect(scanned.map(\.name) == ["Atmo"] && scanned.first?.problem == nil)
    }

    @Test func aPackOfAlternativesGoesInOff() async throws {
        defer { done() }
        try FileManager.default.createDirectory(at: mods.appending(path: "Kept/romfs"), withIntermediateDirectories: true)
        let url = try await archive("Colours.zip", ["Pack/Red/romfs/a", "Pack/Blue/romfs/a", "Pack/notes.txt"])

        await library.addMods(fromArchive: url, for: game)
        // listed off before they moved, after the mods there already
        #expect(GameMods.order(in: mods).map(\.name) == ["Kept", "Blue", "Red"])
        let scanned = GameMods.scan(mods, titleID: Self.id)
        #expect(scanned.map(\.name) == ["Kept", "Blue", "Red"] && scanned.map(\.isOn) == [true, false, false])
        #expect(notice?.contains("Added 2 mods from \u{201C}Colours.zip\u{201D}") == true)
        library.dismissModArchiveNotice(for: game)
        #expect(library.modArchives[game.id] == nil)
    }

    @Test func aTakenNameGetsANumber() async throws {
        defer { done() }
        try FileManager.default.createDirectory(at: mods.appending(path: "Mod/romfs"), withIntermediateDirectories: true)
        let url = try await archive("Mod.zip", ["romfs/a"])

        await library.addMods(fromArchive: url, for: game)
        #expect(contents == ["Mod", "Mod 2", "order.txt"])
        #expect(ModArchive.uniqueNames(["Mod", "Mod", "New"], in: mods) == ["Mod 3", "Mod 4", "New"])
    }

    @Test func namesLoseColonsAndLeadingDots() async throws {
        defer { done() }
        #expect(ModArchive.folderName("..Mod: Remix") == "Mod- Remix")
        #expect(ModArchive.folderName("...") == "Mod")
        #expect(ModArchive.folderName("Red\tMod\nB") == "Red Mod B")
        let url = try await archive(".Hidden.zip", ["Wrap/Part: One/romfs/a", "Wrap/Part: Two/romfs/a"])

        await library.addMods(fromArchive: url, for: game)
        #expect(contents == ["Part- One", "Part- Two", "order.txt"])
        let url2 = try await archive(".Hidden.zip", ["romfs/a"])
        await library.addMods(fromArchive: url2, for: game)
        #expect(contents.contains("Hidden"))
    }

    /// Refused whole: nothing goes into the Mods folder, and the unpack folder goes.
    func expectRefused(_ url: URL, saying words: String) async {
        await library.addMods(fromArchive: url, for: game)
        #expect(contents.isEmpty)
        #expect(library.modStagings.isEmpty)
        #expect(notice?.contains(words) == true, "\(notice ?? "no notice")")
    }

    @Test func refusesAPathUpOutOfTheFolder() async throws {
        defer { done() }
        let url = try await archive("Up.zip", ["romfs/a", "f"], ["-s", ",^f$,../escape,"])
        await expectRefused(url, saying: "Path contains '..'")
        #expect(!FileManager.default.fileExists(atPath: mods.appending(path: "../escape").path))
    }

    @Test func refusesAnAbsolutePathBeforeUnpacking() async throws {
        defer { done() }
        let target = "/tmp/nxplay-archive-\(UUID().uuidString)"
        let url = try await archive("Abs.7z", ["romfs/a", "f"], format: "7zip", ["-P", "-s", ",^f$,\(target),"])
        // an unpacking would say so
        await library.addMods(
            fromArchive: url, for: game,
            run: { arguments in
                arguments.first == "-xf" ? (1, "", "tar: unpacked") : await ModArchive.tar(arguments)
            })
        #expect(contents.isEmpty && library.modStagings.isEmpty && !FileManager.default.fileExists(atPath: target))
        #expect(notice?.contains("absolute paths") == true, "\(notice ?? "no notice")")
    }

    @Test func refusesASymbolicLink() async throws {
        defer { done() }
        let url = try await archive("Link.zip", ["romfs/a"], links: ["hosts": "/etc/hosts"])
        await expectRefused(url, saying: "symbolic link, hosts")
    }

    @Test func aReadOnlyFolderDoesntStayBehind() async throws {
        defer { done() }
        let source = root.appending(path: "read-only", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: source.appending(path: "d"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: source.appending(path: "d/f"))
        try FileManager.default.createSymbolicLink(
            atPath: source.appending(path: "hosts").path, withDestinationPath: "/etc/hosts")
        chmod(source.appending(path: "d").path, 0o555)
        let url = root.appending(path: "ReadOnly.zip")
        let made = await ModArchive.tar(["-cf", url.path, "--format", "zip", "-C", source.path, "d", "hosts"])
        chmod(source.appending(path: "d").path, 0o755)
        try #require(made.code == 0, "\(made.errors)")
        await expectRefused(url, saying: "symbolic link")
    }

    @Test func refusesAnArchiveWithNoMod() async throws {
        defer { done() }
        let url = try await archive("Readme.zip", ["docs/readme.txt", "exefs/main"])
        await expectRefused(url, saying: "no romfs folder, no code plugins (exefs/subsdk\u{2026}) and no code patches")
    }

    @Test func saysWhatTarSaysWhenItFails() async throws {
        defer { done() }
        let url = try await archive("Full.zip", ["romfs/a"])
        await library.addMods(
            fromArchive: url, for: game,
            run: { arguments in
                arguments.first == "-xf"
                    ? (1, "", "tar: romfs/a: No space left on device\ntar: Error exit delayed from previous errors.\n")
                    : await ModArchive.tar(arguments)
            })
        #expect(contents.isEmpty && library.modStagings.isEmpty)
        #expect(notice?.hasSuffix("unpack it:\ntar: romfs/a: No space left on device") == true, "\(notice ?? "no notice")")
    }

    @Test func codePluginsWaitForAGoAhead() async throws {
        defer { done() }
        let url = try await archive("Code.zip", ["romfs/a", "exefs/subsdk9", "exefs/main.npdm"])

        await library.addMods(fromArchive: url, for: game)
        guard case .confirming(let unpacked) = library.modArchives[game.id] else {
            Issue.record("no go-ahead asked")
            return
        }
        #expect(unpacked.mods.map(\.plugins) == [["exefs/subsdk9"]])
        // nothing has moved yet, and the unpack folder is in use
        #expect(contents.count == 1 && contents[0].hasPrefix(ModArchive.stagingPrefix))
        await library.removeModLeftovers(for: game).value
        #expect(contents.count == 1)

        await library.finishAddingMods(for: game, install: false)?.value
        #expect(contents.isEmpty && library.modArchives[game.id] == nil && library.modStagings.isEmpty)

        await library.addMods(fromArchive: url, for: game)
        await library.finishAddingMods(for: game, install: true)?.value
        #expect(contents == ["Code", "order.txt"] && library.modStagings.isEmpty)
        #expect(GameMods.scan(mods, titleID: Self.id).first?.plugins == ["subsdk9"])
    }

    /// Code patches change the game's code when nxnative builds it (2.11.0): they ask as plugins do.
    @Test func codePatchesWaitForAGoAhead() async throws {
        defer { done() }
        let url = try await archive("60fps.zip", ["atmosphere/exefs_patches/60fps/0123456789ABCDEF.ips"])
        await library.addMods(fromArchive: url, for: game)
        guard case .confirming(let unpacked) = library.modArchives[game.id] else {
            Issue.record("no go-ahead asked")
            return
        }
        #expect(unpacked.mods.map(\.patches) == [["atmosphere/exefs_patches/60fps/0123456789ABCDEF.ips"]])
        #expect(unpacked.mods.map(\.plugins) == [[]])
        await library.finishAddingMods(for: game, install: true)?.value
        #expect(contents == ["60fps", "order.txt"])
        #expect(GameMods.scan(mods, titleID: Self.id).first?.patches.count == 1)
    }

    @Test func findsPluginsInEveryLayout() async throws {
        defer { done() }
        let url = try await archive(
            "Deep.zip",
            ["atmosphere/contents/\(Self.id)/exefs/subsdk1", "atmosphere/contents/\(Self.id)/romfs/a", "ExeFS/subsdk2"])
        await library.addMods(fromArchive: url, for: game)
        guard case .confirming(let unpacked) = library.modArchives[game.id] else {
            Issue.record("no go-ahead asked")
            return
        }
        // the host opens ExeFS as exefs on a volume that ignores case
        #expect(unpacked.mods.map(\.plugins) == [["atmosphere/contents/\(Self.id)/exefs/subsdk1", "ExeFS/subsdk2"]])
        await library.finishAddingMods(for: game, install: false)?.value
    }

    @Test func leftoversGoButNotTheOnesInUse() async throws {
        defer { done() }
        let old = mods.appending(path: ModArchive.stagingPrefix + "old", directoryHint: .isDirectory)
        let busy = mods.appending(path: ModArchive.stagingPrefix + "busy", directoryHint: .isDirectory)
        for folder in [old, busy, mods.appending(path: "Mod/romfs")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try Data("x".utf8).write(to: old.appending(path: "file"))
        library.modStagings.insert(busy)

        await library.removeModLeftovers(for: game).value
        #expect(contents == [busy.lastPathComponent, "Mod"])
    }
}
