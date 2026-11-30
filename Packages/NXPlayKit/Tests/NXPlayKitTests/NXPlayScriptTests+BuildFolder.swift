import Foundation
import Testing

/// A game whose files were removed to free space: nxnative builds it from what its build extracted (extract/v*).
extension NXPlayScriptTests {
    /// Built once, then the game files removed and what the build extracted of them left, as nxnative leaves it.
    private func withoutGameFiles() throws {
        #expect(try nxplay(["--build-only"]).0 == 0)
        let version = build.appending(path: "extract/v0", directoryHint: .isDirectory)
        for file in ["ExeFS/main", "ExeFS/main.npdm", "RomFS.img"] {
            try write(version.appending(path: file), "extracted")
        }
        try FileManager.default.removeItem(at: game.appending(path: "Game.nsp"))
    }

    /// New nxnative code since the build: what a play after an update finds.
    private func newNXNativeCode() throws {
        try write(repo.appending(path: "dm/tools/patch_nso.py"), "# the rewriter, changed\n")
        try git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "-am", "change")
    }

    private var builds: Int {
        ((try? String(contentsOf: root.appending(path: "built"), encoding: .utf8)) ?? "")
            .split(separator: "\n").count
    }

    @Test func aGameWithoutItsFilesRebuildsFromItsBuild() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try withoutGameFiles()
        try newNXNativeCode()

        let (status, output) = try nxplay(["--build-only"])
        #expect(status == 0, "\(output)")
        #expect(output.contains("no game files: building from what 0100000000001000_build extracted"), "\(output)")
        #expect(builds == 2)
        #expect(try String(contentsOf: root.appending(path: "from"), encoding: .utf8) == build.path)

        #expect(try nxplay(["--rebuild", "--build-only"]).0 == 0)
        #expect(builds == 3)
    }

    /// Without the extracted game, or with a Switch 2 game's DLC images beside it (which nxnative takes only with the
    /// NUP), the build plays as it is after an update, and an explicit rebuild says why it can't.
    @Test func aGameWithNothingToBuildFromPlaysItsBuild() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try withoutGameFiles()
        try write(game.appending(path: "aoc/1.img"), "dlc")
        try newNXNativeCode()

        let (status, output) = try nxplay(["--build-only"])
        #expect(status == 0, "\(output)")
        #expect(output.contains("playing the current build"), "\(output)")
        #expect(builds == 1)

        try FileManager.default.removeItem(at: game.appending(path: "aoc"))
        try FileManager.default.removeItem(at: build.appending(path: "extract/v0/RomFS.img"))
        let (rebuild, rebuildOutput) = try nxplay(["--rebuild", "--build-only"])
        #expect(rebuild == 1, "\(rebuildOutput)")
        #expect(rebuildOutput.contains("put them back to build"), "\(rebuildOutput)")
        #expect(builds == 1)
    }

    /// One program of a multi-program application is picked from the game files, which nxnative's build folder input
    /// can't do.
    @Test func aProgramIsntBuiltFromTheBuild() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try withoutGameFiles()
        let process = try nxplay(["--rebuild", "--build-only"], after: ["--program", "1"])
        #expect(process.0 == 1, "\(process.1)")
        #expect(builds == 1)
    }
}
