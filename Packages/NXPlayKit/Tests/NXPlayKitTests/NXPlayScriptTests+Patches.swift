import Foundation
import Testing

/// Mods' ExeFS code patches (DM_EXEFS_PATCHES, from NX Play): nxnative bakes them into the game's code when it builds,
/// so a build made with other patches is rebuilt.
extension NXPlayScriptTests {
    private var buildCount: Int {
        ((try? String(contentsOf: root.appending(path: "built"), encoding: .utf8)) ?? "")
            .split(separator: "\n").count
    }

    private var bakedPatches: String {
        (try? String(contentsOf: root.appending(path: "patches"), encoding: .utf8)) ?? ""
    }

    @Test func changedCodePatchesRebuildTheGame() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let patches = game.appending(path: "Mods/60fps/exefs_patches/60fps", directoryHint: .isDirectory)
        try write(patches.appending(path: "0123456789ABCDEF.ips"), "PATCHEOF")
        let on = ["DM_EXEFS_PATCHES": patches.path]

        #expect(try nxplay(["--build-only"], environment: on).0 == 0)
        #expect(buildCount == 1 && bakedPatches == patches.path)
        let same = try nxplay(["--build-only"], environment: on)
        #expect(same.0 == 0 && buildCount == 1, "\(same.1)")

        // a patch file added to an enabled mod
        try write(patches.appending(path: "FEDCBA9876543210.ips"), "PATCHEOF")
        let changed = try nxplay(["--build-only"], environment: on)
        #expect(changed.0 == 0, "\(changed.1)")
        #expect(changed.1.contains("the mods' code patches changed since the game was built: rebuilding"), "\(changed.1)")
        #expect(buildCount == 2)

        // the mod turned off: NX Play says none
        #expect(try nxplay(["--build-only"], environment: ["DM_EXEFS_PATCHES": ""]).0 == 0)
        #expect(buildCount == 3 && bakedPatches == "")

        // from the Terminal, without NX Play's word on them, the build stays as it is
        #expect(try nxplay(["--build-only"]).0 == 0)
        #expect(buildCount == 3)
    }
}
