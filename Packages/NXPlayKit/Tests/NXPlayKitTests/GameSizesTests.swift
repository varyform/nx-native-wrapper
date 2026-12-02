import Foundation
import Testing

@testable import NXPlayKit

/// Get Info's storage and build facts (GameSizes, BuiltWith).
@Suite struct GameSizesTests {
    let root: URL
    static let id = "0100000000010000"

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-sizes-\(UUID().uuidString)", directoryHint: .isDirectory)
        let build = "Game/\(Self.id)_build"
        for path in [
            "Game/Game [\(Self.id)][v0].nsp", "Game/Game.ipa", "\(build)/start_mac.sh", "\(build)/extract/v0/icon.jpg",
            "\(build)/patched_v0/main", "\(build)/run/save/progress.bin", "\(build)/run/save_device/system.bin",
            "\(build)/cheats/0123456789ABCDEF.txt", "\(build)/sdmc/mod/config.ini",
            "\(build)/glslc_play/v0/0123456789abcdef.glslc", "\(build)/shader/cache/cas.db",
            "Game/Mods/HD/romfs/a.bin",
        ] {
            try write(path)
        }
        let host = root.appending(path: "\(build)/tools/dmhost")
        try write("\(build)/tools/dmhost")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: host.path)
    }

    private func write(_ path: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: 5000).write(to: url)
    }

    private var game: Game { GameScanner.game(at: root.appending(path: "Game"))! }

    @Test func eachPartCountsOnce() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let sizes = GameSizes.measure(game, cache: nil)
        #expect(
            sizes.parts.map(\.kind)
                == [.gameFiles, .build, .shaderCache, .ipa, .saves, .cheats, .sdCard, .playShaders, .mods])
        let size = Dictionary(uniqueKeysWithValues: sizes.parts.map { ($0.kind, $0.size) })
        // the save and the device save, apart from the build, which leaves them out as removing it keeps them
        #expect(size[.saves] ?? 0 >= 10000)
        let build = try #require(size[.build])
        let whole = CleanupScanner.size(of: root.appending(path: "Game/\(Self.id)_build"))
        let apart = [GameSizes.Kind.shaderCache, .saves, .cheats, .sdCard, .playShaders].compactMap { size[$0] }
        #expect(build + apart.reduce(0, +) <= whole)
        #expect(sizes.total == sizes.parts.reduce(0) { $0 + $1.size })
        #expect(sizes.removable == sizes.parts.filter(\.kind.isRemovable).reduce(0) { $0 + $1.size })
        #expect(sizes.removable < sizes.total)
    }

    @Test func aBuildNamesTheNXNativeCommitItWasMadeWith() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = root.appending(path: "nxnative", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: repo.appending(path: "a.txt"))
        for arguments in [
            ["init", "-q"], ["add", "-A"], ["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "-m", "a"],
        ] {
            #expect(ProfileNews.git(repo, arguments) != nil)
        }
        let tree = try #require(ProfileNews.git(repo, ["rev-parse", "HEAD^{tree}"]))
        let hash = try #require(ProfileNews.git(repo, ["log", "-1", "--format=%h"]))
        let build = root.appending(path: "Game/\(Self.id)_build", directoryHint: .isDirectory)
        try Data("#!/bin/sh\n# nxnative tree \(tree)\ncd run\n".utf8).write(
            to: build.appending(path: GameScanner.launcherName))

        #expect(BuiltWith.find(repo: repo, build: build)?.hash == hash)
        try Data("#!/bin/sh\n# nxnative tree 0000000000000000000000000000000000000000\n".utf8).write(
            to: build.appending(path: GameScanner.launcherName))
        #expect(BuiltWith.find(repo: repo, build: build) == nil)
    }
}
