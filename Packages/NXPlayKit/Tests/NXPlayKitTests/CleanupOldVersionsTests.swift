import Foundation
import Testing

@testable import NXPlayKit

/// Free Up Space's No longer used: the extracted game of updates a newer one replaced.
@MainActor @Suite struct CleanupOldVersionsTests {
    let root: URL
    let build: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-old-versions-\(UUID().uuidString)", directoryHint: .isDirectory)
        build = root.appending(path: "It's a Game/0100000000010000_build", directoryHint: .isDirectory)
        try write("../Game [0100000000010000][v0].nsp", size: 100)
        try write("tools/dmhost", executable: true)
        for version in ["v0", "v65536", "v196608", "v262144"] {
            try write("extract/\(version)/RomFS.img", size: 20_000)
        }
        try write("extract/v65536.partial/RomFS.img", size: 10)
        try launcher("v196608")
    }

    private func write(_ path: String, size: Int = 1, executable: Bool = false) throws {
        let file = build.appending(path: path).standardizedFileURL
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: size).write(to: file)
        if executable {
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
    }

    /// As nxnative prints it, the folder's apostrophe quoted for the shell.
    private func launcher(_ version: String) throws {
        let quoted = build.path.replacing("'", with: "'\\''")
        try "#!/bin/sh\ncd '\(quoted)/run' && DM_ROMFS='\(quoted)/extract/\(version)/RomFS.img' '\(quoted)/tools/dmhost'\n"
            .write(to: build.appending(path: GameScanner.launcherName), atomically: true, encoding: .utf8)
    }

    private var listed: [String] { CleanupScanner.oldVersions(of: build).map(\.lastPathComponent) }

    /// v262144 is from a build that hasn't finished: the next one goes on from it.
    @Test func onlyVersionsOlderThanTheOneInUse() throws {
        #expect(listed == ["v0", "v65536"])
        try launcher("v0")
        #expect(listed.isEmpty)
        try FileManager.default.removeItem(at: build.appending(path: GameScanner.launcherName))
        #expect(listed.isEmpty)  // no telling which one the game needs
    }

    @Test func theImageAnIPAStillNeedsStays() throws {
        try "\(build.path)/extract/v65536/RomFS.img\n"
            .write(to: build.appending(path: "ipa-game-files"), atomically: true, encoding: .utf8)
        #expect(listed == ["v0"])
    }

    @Test func theyCountOnceAndGoAlone() async throws {
        try write("obsolete/old.bin", size: 5000)
        let game = try #require(GameScanner.scan(roots: [root]).first)
        let files = CleanupScanner.files(of: game, busy: false)
        #expect(files.filter { $0.kind == .obsolete }.map(\.role) == [.obsolete, .oldVersion, .oldVersion])
        let whole = CleanupScanner.buildContents(build).reduce(0) { $0 + CleanupScanner.size(of: $1) }
        let parts = files.filter { $0.role == .build || $0.kind == .obsolete }.reduce(0) { $0 + $1.size }
        #expect(parts == whole)

        let sizes = GameSizes.measure(game, cache: nil)
        let unused = try #require(sizes.parts.first { $0.kind == .obsolete })
        #expect(unused.size >= 45_000 && unused.url?.lastPathComponent == build.lastPathComponent)

        let cleanup = Cleanup()
        await cleanup.scan(games: [game], busy: [])
        cleanup.toggle(.obsolete)
        cleanup.confirmation = Cleanup.phrase
        await cleanup.delete()
        #expect(listed.isEmpty)
        #expect(FileManager.default.fileExists(atPath: build.appending(path: "extract/v196608/RomFS.img").path))
        #expect(FileManager.default.fileExists(atPath: build.appending(path: "extract/v262144/RomFS.img").path))
        #expect(GameScanner.game(at: game.folder)?.state == .ready)
    }
}
