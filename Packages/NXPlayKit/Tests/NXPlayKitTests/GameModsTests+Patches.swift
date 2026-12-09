import Foundation
import Testing

@testable import NXPlayKit

/// A mod's ExeFS code patches, which nxnative bakes into the game's code when it builds (DM_EXEFS_PATCHES).
extension GameModsTests {
    /// A patch file in a folder of a mod, the folder made as needed.
    func patch(_ folder: URL, _ name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("PATCHEOF".utf8).write(to: folder.appending(path: name))
    }

    @Test func codePatchesAreFoundInTheLayoutsTheyComeIn() throws {
        let atmosphere = mods.appending(path: "Atmo/atmosphere/exefs_patches/60fps", directoryHint: .isDirectory)
        let plain = mods.appending(path: "Plain", directoryHint: .isDirectory)
        let beside = mods.appending(path: "Module/exefs_patches/x", directoryHint: .isDirectory)
        try patch(atmosphere, "0123456789ABCDEF.ips")
        try patch(plain, "game.pchtxt")
        try patch(beside, "0123456789ABCDEF.ips")
        try Data("NSO0".utf8).write(to: beside.appending(path: "main"))  // nxnative refuses patches beside a module
        try mod("Files", ["a"])
        try patch(mods.appending(path: "Files/romfs"), "x.ips")  // a game's file, not a patch

        let found = Dictionary(uniqueKeysWithValues: GameMods.scan(mods, titleID: Self.id).map { ($0.name, $0) })
        #expect(found["Atmo"]?.patches.map { Self.same($0.path) } == [Self.same(atmosphere.path)])
        #expect(found["Atmo"]?.problem == nil && found["Atmo"]?.hasOtherCode == false)
        #expect(found["Plain"]?.patches.map { Self.same($0.path) } == [Self.same(plain.path)])
        #expect(found["Module"]?.patches.isEmpty == true && found["Module"]?.problem == .noRomFS)
        #expect(found["Files"]?.patches.isEmpty == true)

        // a folder of alternatives isn't one mod with all of them: each is a mod of its own
        let pack = mods.appending(path: "Pack", directoryHint: .isDirectory)
        try patch(pack.appending(path: "30fps/atmosphere/exefs_patches/30fps"), "0123456789ABCDEF.ips")
        try patch(pack.appending(path: "60fps/atmosphere/exefs_patches/60fps"), "0123456789ABCDEF.ips")
        #expect(GameMods.patchFolders(in: pack).isEmpty)
        #expect(GameMods.patchFolders(in: pack.appending(path: "60fps")).count == 1)
        try FileManager.default.removeItem(at: pack)

        // the mods that load, in their order
        try Data("on\tPlain\noff\tFiles\non\tAtmo\n".utf8).write(to: mods.appending(path: "order.txt"))
        let value = GameMods.exefsPatches(GameMods.scan(mods, titleID: Self.id))
        #expect(value.split(separator: ":").map { Self.same(String($0)) } == [plain, atmosphere].map { Self.same($0.path) })
    }

    /// An iPhone build packs the game files of the mods that load, in their order, and leaves out code alone.
    @Test func anIPhoneBuildTakesTheGameFilesOfTheModsThatLoad() throws {
        try mod("First", ["a"])
        try mod("Off", ["b"])
        try mod("Second", ["c"])
        try patch(mods.appending(path: "Code"), "game.pchtxt")
        try Data("on\tSecond\non\tCode\noff\tOff\non\tFirst\n".utf8).write(to: mods.appending(path: "order.txt"))
        let value = GameMods.iosRomFS(GameMods.scan(mods, titleID: Self.id))
        #expect(value.split(separator: ":").map { Self.same(String($0)) }
            == ["Second", "First"].map { Self.same(mods.appending(path: "\($0)/romfs").path) })
    }
}
