import Foundation
import Testing

@testable import NXPlayKit

/// The games folders are watched for games coming and going (FolderWatch.gameChanges, Library.watchGames), not for
/// what builds and plays write.
struct GamesWatchTests {
    @Test func onlyWhatCanChangeTheGamesCounts() {
        let root = "/Volumes/Games/Switch"
        for path in ["Zelda", "Zelda/Zelda.nsp", "Zelda.nsp", "Zelda/Mods", "Zelda/nxnative"] {
            #expect(FolderWatch.isGameChange("\(root)/\(path)", root: root), "\(path)")
        }
        for path in [
            "", "Zelda/01007EF00011E000_build", "Zelda/01007EF00011E000_build/run/save/0", "01007EF00011E000_build/x",
            "Zelda/Mods/a/romfs", ".DS_Store", "Zelda/.DS_Store", "Zelda/._Zelda.nsp",
        ] {
            #expect(!FolderWatch.isGameChange("\(root)/\(path)", root: root), "\(path)")
        }
        #expect(!FolderWatch.isGameChange("/Volumes/Games/Switch 2/Zelda", root: root))  // another folder
    }

    @Test func seesAGameCopiedInButNotABuildWriting() async throws {
        let root = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-watch-\(UUID().uuidString)", directoryHint: .isDirectory)
        let build = root.appending(path: "Zelda/01007EF00011E000_build/run", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: build, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let watch = { FolderWatch.gameChanges(roots: [root]) }
        // FSEvents can tell of the setup's own folders after a watch starts (on a slow CI runner it did): wait for quiet
        var tries = 0
        while tries < 5, try await GameModsTests.first(watch(), after: {}) { tries += 1 }

        #expect(try await GameModsTests.first(watch()) { try Data([1]).write(to: build.appending(path: "save")) } == false)
        #expect(try await GameModsTests.first(watch()) { try Data([1]).write(to: root.appending(path: ".DS_Store")) } == false)
        #expect(
            try await GameModsTests.first(watch()) {
                let game = root.appending(path: "Metroid", directoryHint: .isDirectory)
                try FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
                try Data([1]).write(to: game.appending(path: "Metroid.nsp"))
            } == true)
    }
}

/// In a build folder: builds, Mac apps and IPAs coming and going, and a build's naming files; not what a build or a
/// play writes inside it.
extension GamesWatchTests {
    @Test func seesWhatComesAndGoesInABuildFolder() {
        let root = "/Volumes/Fast/Builds"
        for path in [
            "01007EF00011E000_build", "Zelda.app", "Zelda.ipa", "01007EF00011E000_build/nxplay-game",
            "01007EF00011E000_build/nxplay-ipa",
        ] {
            #expect(FolderWatch.isBuildRootChange("\(root)/\(path)", root: root), "\(path)")
        }
        for path in [
            "01007EF00011E000_build/run/save/progress.bin", "01007EF00011E000_build/start_mac.sh",
            "Zelda.app/Contents/Info.plist", ".DS_Store", ".01007EF00011E000_build.before-rebuild",
        ] {
            #expect(!FolderWatch.isBuildRootChange("\(root)/\(path)", root: root), "\(path)")
        }
    }
}
