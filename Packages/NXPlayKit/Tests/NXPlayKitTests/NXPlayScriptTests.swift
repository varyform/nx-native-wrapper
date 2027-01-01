import Foundation
import Testing

/// The nxplay script itself, run against a fake nxnative whose build script only records its arguments and writes a
/// build: nxplay runs with set -e and pipefail, so a helper that fails where nothing checks it ends a rebuild with
/// exit 1 and no word of why (issue #36).
@Suite struct NXPlayScriptTests {
    let root: URL
    var game: URL { root.appending(path: "Game", directoryHint: .isDirectory) }
    var build: URL { game.appending(path: "0100000000001000_build", directoryHint: .isDirectory) }
    var repo: URL { root.appending(path: "nxnative", directoryHint: .isDirectory) }

    static let script = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "nxplay")

    /// Writes a launcher and a host to `build` and says the run command, as nxnative's build does; it takes the
    /// options nxplay looks for (--glslc-play, --aoc-dir).
    static let fakeBuild = """
        # takes --glslc-play and --aoc-dir, as nxplay checks before passing them, and a build folder for the game
        # (def existing_build_folder); bakes mods' --exefs-patches (DM_EXEFS_PATCHES)
        import os, sys
        game = sys.argv[1]
        if game.endswith('_build'): game = os.path.dirname(game)
        b = os.path.join(game, '0100000000001000_build')
        for d in ('run', 'tools', 'patched_v0'): os.makedirs(os.path.join(b, d), exist_ok=True)
        host = os.path.join(b, 'tools/dmhost')
        open(host, 'w').write('#!/bin/sh\\necho "host ran album=$DM_ALBUM_DIR"\\necho "save=$DM_SAVE"\\n'); os.chmod(host, 0o755)
        open(os.path.join(os.path.dirname(game), 'built'), 'a').write(' '.join(sys.argv[2:]) + '\\n')
        open(os.path.join(os.path.dirname(game), 'from'), 'w').write(sys.argv[1])
        open(os.path.join(os.path.dirname(game), 'patches'), 'w').write(os.environ.get('DM_EXEFS_PATCHES', '(unset)'))
        # program 1 of a multi-program application, rebuilt with it
        p1 = os.path.join(game, '0100000000001001_build')
        if os.path.isdir(p1): open(os.path.join(p1, 'rebuilt'), 'w').write('new')
        print('done: the game runs on the Mac with this command')
        print(f"cd '{b}/run' && DM_SAVE='{b}/run/save' '{host}' '{b}/patched_v0'")
        """

    /// Records the mod it prepares and writes its exefs/nxnative, as nxnative's prepare_mod.py does.
    static let fakePrepare = """
        import os, sys
        mod = sys.argv[1]
        os.makedirs(os.path.join(mod, 'exefs/nxnative'), exist_ok=True)
        open(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(mod))), 'prepared'), 'a').write(mod + '\\n')
        """

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-script-\(UUID().uuidString)", directoryHint: .isDirectory)
        try write(repo.appending(path: "scripts/build_ipa_from_nsp.py"), Self.fakeBuild)
        try write(repo.appending(path: "dm/gfx/nvn/dmsh_chain.h"), "#define DMSH_CHAIN \"c1\"\n")
        try write(repo.appending(path: "dm/gfx/tools/dmsh_live.py"), "")
        try write(repo.appending(path: "dm/tools/patch_nso.py"), "# the rewriter\n")
        try write(repo.appending(path: "scripts/prepare_mod.py"), Self.fakePrepare)
        try git("init", "-q")
        try git("add", "-A")
        try git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "-m", "fake")
        try write(game.appending(path: "Game.nsp"), "game files")
        try write(root.appending(path: "prod.keys"), "")
    }

    func write(_ url: URL, _ text: String) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func git(_ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.arguments = ["-C", repo.path] + arguments
        try process.run()
        process.waitUntilExit()
    }

    /// nxplay's exit status and output
    func nxplay(_ arguments: [String], after: [String] = [], environment extra: [String: String] = [:]) throws -> (
        Int32, String
    ) {
        let process = Process()
        process.executableURL = Self.script
        process.arguments = arguments + [game.path] + after
        process.environment = ProcessInfo.processInfo.environment.merging(
            [
                "NXNATIVE": repo.path, "NX_KEYS": root.appending(path: "prod.keys").path,
                "NXPLAY_VENV": root.appending(path: "no-venv").path, "NO_COLOR": "1",
                "NXPLAY_UPDATE": "update",
            ].merging(extra) { $1 }
        ) { $1 }
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        process.standardInput = FileHandle.nullDevice
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, text)
    }

    /// A build from before 2.3.0, never played since: no glslc_play folder. Its rebuild stopped at once (issue #36).
    @Test func aBuildNeverPlayedSinceRebuilds() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let (first, firstOutput) = try nxplay(["--build-only"])
        #expect(first == 0, "\(firstOutput)")
        #expect(!FileManager.default.fileExists(atPath: build.appending(path: "glslc_play").path))

        let (status, output) = try nxplay(["--rebuild", "--build-only"])
        #expect(status == 0, "\(output)")
        let built = try String(contentsOf: root.appending(path: "built"), encoding: .utf8)
        #expect(built.split(separator: "\n").count == 2, "\(built)")
    }

    /// A multi-program application whose program 1 was built alone (its launcher in program 1's build) rebuilds
    /// whole, its launcher now program 0's: program 1's rebuilt build stays, the clone made before the rebuild goes.
    @Test func aRebuildWhoseLauncherMovesKeepsTheOtherBuild() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let program1 = game.appending(path: "0100000000001001_build", directoryHint: .isDirectory)
        try write(program1.appending(path: "tools/dmhost"), "#!/bin/sh\n")
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: program1.appending(path: "tools/dmhost").path)
        try write(program1.appending(path: "rebuilt"), "old")
        try write(program1.appending(path: "start_mac.sh"), "#!/bin/sh\n# nxnative tree 0\ncd /nowhere\n")
        try FileManager.default.setAttributes(
            [.modificationDate: Date.now.addingTimeInterval(60)],
            ofItemAtPath: program1.appending(path: "start_mac.sh").path)

        let (status, output) = try nxplay(["--rebuild", "--build-only"])
        #expect(status == 0, "\(output)")
        #expect(!output.contains("did not finish"), "\(output)")
        #expect(try String(contentsOf: program1.appending(path: "rebuilt"), encoding: .utf8) == "new")
        let left = try FileManager.default.contentsOfDirectory(atPath: game.path).filter { $0.hasSuffix(".before-rebuild") }
        #expect(left.isEmpty, "\(left)")
    }

    /// A play with the translator on, of a build whose nxnative tree the checkout no longer has (a rewritten
    /// upstream): its shader chain can't be read, and it plays all the same.
    @Test func aPlayOfABuildFromAForgottenTreeStarts() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let launcher = build.appending(path: "start_mac.sh")
        let text = try String(contentsOf: launcher, encoding: .utf8)
        try text.replacingOccurrences(
            of: #"# nxnative tree \w+"#, with: "# nxnative tree 0123456789abcdef0123456789abcdef01234567",
            options: .regularExpression
        ).write(to: launcher, atomically: true, encoding: .utf8)

        let (status, output) = try nxplay(
            [], environment: ["NXPLAY_NVN_RUNTIME": "1", "NXPLAY_UPDATE": "current"])
        #expect(status == 0, "\(output)")
        #expect(output.contains("host ran"), "\(output)")
    }

    /// The pictures a game saves to its album go where nxnative's Mac app puts them, not into the build, which Free
    /// Up Space deletes; a player's own folder wins.
    @Test func aPlaySavesAlbumPicturesOutsideTheBuild() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let pictures = FileManager.default.homeDirectoryForCurrentUser.path + "/Pictures/nxnative/0100000000001000"
        let (status, output) = try nxplay([], environment: ["NXPLAY_UPDATE": "current"])
        #expect(status == 0, "\(output)")
        #expect(output.contains("host ran album=\(pictures)\n"), "\(output)")
        let own = try nxplay([], environment: ["NXPLAY_UPDATE": "current", "DM_ALBUM_DIR": "/elsewhere"])
        #expect(own.1.contains("host ran album=/elsewhere\n"), "\(own.1)")
    }

    /// A save folder of the player's (DM_SAVE, one on an APFS volume for a game on exFAT) is the one the game plays
    /// with, though the launcher sets the build's inline (issue #37).
    @Test func aPlayersOwnSaveFolderIsUsed() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let (status, output) = try nxplay([], environment: ["NXPLAY_UPDATE": "current"])
        #expect(status == 0, "\(output)")
        #expect(output.contains("save=\(build.path)/run/save\n"), "\(output)")
        #expect(!output.contains("isn't APFS"), "\(output)")

        let own = root.appending(path: "Saves/Game").path
        let mine = try nxplay([], environment: ["NXPLAY_UPDATE": "current", "DM_SAVE": own])
        #expect(mine.0 == 0, "\(mine.1)")
        #expect(mine.1.contains("save: \(own) (DM_SAVE)"), "\(mine.1)")
        #expect(mine.1.contains("save=\(own)\n"), "\(mine.1)")
    }

    /// NX Play's save folder: the game's own folder in it, made before the host runs.
    @Test func aPlayUsesTheSaveFolder() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let saves = root.appending(path: "My Saves").path
        let id = build.lastPathComponent.dropLast("_build".count).uppercased()
        let (status, output) = try nxplay([], environment: ["NXPLAY_UPDATE": "current", "NXPLAY_SAVE_ROOT": saves])
        #expect(status == 0, "\(output)")
        #expect(output.contains("save=\(saves)/\(id)/save\n"), "\(output)")
        #expect(FileManager.default.fileExists(atPath: "\(saves)/\(id)/save"))
        let off = try nxplay([], environment: ["NXPLAY_UPDATE": "current", "NXPLAY_SAVE_ROOT": ""])
        #expect(off.1.contains("save=\(build.path)/run/save\n"), "\(off.1)")
    }

    /// A play through the game's Mac app sets the app's own switch for nxnative's prewarm contributions from NX
    /// Play's Settings: the switch is in the app's settings window, which the play skips.
    @Test func aPlayThroughTheMacAppSetsItsPrewarmSwitch() throws {
        let bundle = "info.varyform.nxplay-test.\(UUID().uuidString.lowercased())"
        defer {
            try? FileManager.default.removeItem(at: root)
            _ = try? run("/usr/bin/defaults", "delete", bundle)
            // the domain's file stays, empty, after its last key goes
            try? FileManager.default.removeItem(
                at: FileManager.default.homeDirectoryForCurrentUser.appending(
                    path: "Library/Preferences/\(bundle).plist"))
        }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let app = game.appending(path: "Game.app/Contents", directoryHint: .isDirectory)
        try write(app.appending(path: "MacOS/dmhost"), "#!/bin/sh\n")
        try write(app.appending(path: "MacOS/nxnative"), "#!/bin/sh\necho app ran\n")
        for tool in ["dmhost", "nxnative"] {
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: app.appending(path: "MacOS/\(tool)").path)
        }
        let plist: [String: String] = ["CFBundleIdentifier": bundle, "DMTitleID": "0100000000001000"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: app.appending(path: "Info.plist"))
        // packed with the build's code (Make Mac App records it), so Play starts the app
        let launcher = try String(contentsOf: build.appending(path: "start_mac.sh"), encoding: .utf8)
        let tree = launcher.split(separator: "\n").first { $0.hasPrefix("# nxnative tree ") }?.dropFirst(16) ?? ""
        try write(build.appending(path: "app.tree"), "\(tree)\n")
        let home = root.appending(path: "home").path
        for (setting, expected) in [("0", "0"), ("1", "1")] {
            let (status, output) = try nxplay(
                [], environment: ["NXPLAY_UPDATE": "current", "NXPLAY_PREWARM_UPLOAD": setting, "HOME": home])
            #expect(status == 0, "\(output)")
            #expect(output.contains("app ran"), "\(output)")
            let read = try run("/usr/bin/defaults", "read", bundle, "prewarm.upload")
            #expect(read.trimmingCharacters(in: .whitespacesAndNewlines) == expected)
        }
    }

    /// A tool's output.
    private func run(_ tool: String, _ arguments: String...) throws -> String {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return text
    }

    /// A clone of the fake nxnative, a commit behind it: the new commit removes a header, changes the file that
    /// included it and another header, and adds a profile. Its path, for NXNATIVE.
    private func checkoutBehind() throws -> URL {
        try write(repo.appending(path: "dm/gfx/nvn/cover.h"), "// cover\n")
        try write(repo.appending(path: "dm/gfx/nvn/mtl.m"), "#include \"cover.h\"\n")
        try write(repo.appending(path: "dm/gfx/nvn/obj.h"), "// v1\n")
        try git("add", "-A")
        try git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "-m", "cover")
        let checkout = root.appending(path: "checkout", directoryHint: .isDirectory)
        try git("clone", "-q", repo.path, checkout.path)
        try FileManager.default.removeItem(at: repo.appending(path: "dm/gfx/nvn/cover.h"))
        try write(repo.appending(path: "dm/gfx/nvn/mtl.m"), "// no cover\n")
        try write(repo.appending(path: "dm/gfx/nvn/obj.h"), "// v2\n")
        try write(repo.appending(path: "dm/games/0100000000001000/game.tsv"), "profile\n")
        try git("add", "-A")
        try git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "-m", "no cover")
        return checkout
    }

    /// An update cut off halfway left some files the new commit's and the rest the old one's: every merge after it
    /// refused them, and the build mixed both, a header gone while a file still included it (issue #36). The next
    /// update finishes it.
    @Test func anUpdateCutOffHalfwayIsFinished() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let checkout = try checkoutBehind()
        // the cut: the header removed, the other one changed and the profile written, the file that included it not
        // yet changed. A changed file is what git's read-tree -m refused, so 2.5.2's check never finished one
        try FileManager.default.removeItem(at: checkout.appending(path: "dm/gfx/nvn/cover.h"))
        try write(checkout.appending(path: "dm/gfx/nvn/obj.h"), "// v2\n")
        try write(checkout.appending(path: "dm/games/0100000000001000/game.tsv"), "profile\n")

        let (status, output) = try nxplay(["--build-only"], environment: ["NXNATIVE": checkout.path])
        #expect(status == 0, "\(output)")
        #expect(output.contains("cut off halfway"), "\(output)")
        #expect(!output.contains("could not update"), "\(output)")
        let mtl = try String(contentsOf: checkout.appending(path: "dm/gfx/nvn/mtl.m"), encoding: .utf8)
        #expect(mtl == "// no cover\n")
    }

    /// A fetch that lost a race with another one in the same checkout ("cannot lock ref"), which only the first try
    /// hits, still brings the update.
    @Test func aFetchThatLostARaceIsTriedAgain() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let checkout = try checkoutBehind()
        let bin = root.appending(path: "bin", directoryHint: .isDirectory)
        let raced = root.appending(path: "raced").path
        try write(bin.appending(path: "git"), """
            #!/bin/bash
            if [[ " $* " == *" fetch "* && ! -e '\(raced)' ]]; then
              touch '\(raced)'
              echo "error: cannot lock ref 'refs/remotes/origin/main': is at 1 but expected 2" >&2
              exit 1
            fi
            exec /usr/bin/git "$@"
            """)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: bin.appending(path: "git").path)
        let path = bin.path + ":" + (ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin")

        let (status, output) = try nxplay(["--build-only"], environment: ["NXNATIVE": checkout.path, "PATH": path])
        #expect(status == 0, "\(output)")
        #expect(FileManager.default.fileExists(atPath: raced))
        #expect(!output.contains("cannot lock ref"), "\(output)")
        #expect(!output.contains("could not update"), "\(output)")
        let mtl = try String(contentsOf: checkout.appending(path: "dm/gfx/nvn/mtl.m"), encoding: .utf8)
        #expect(mtl == "// no cover\n")
    }

    /// A change of the player's own in the checkout is never overwritten: the update stops and says so.
    @Test func anEditOfTheirOwnStopsTheUpdate() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let checkout = try checkoutBehind()
        try write(checkout.appending(path: "dm/gfx/nvn/mtl.m"), "// my own change\n")

        let (status, output) = try nxplay(["--build-only"], environment: ["NXNATIVE": checkout.path])
        #expect(status == 0, "\(output)")
        #expect(output.contains("could not update"), "\(output)")
        let mtl = try String(contentsOf: checkout.appending(path: "dm/gfx/nvn/mtl.m"), encoding: .utf8)
        #expect(mtl == "// my own change\n")
    }

    /// A mod's code plugins are rewritten for nxnative before the play that first loads them, and again only once
    /// nxnative's rewriter changed.
    @Test func aModsCodeIsPreparedOnceForEachRewriter() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let mod = game.appending(path: "Mods/Compass", directoryHint: .isDirectory)
        try write(mod.appending(path: "exefs/subsdk9"), "NSO0")
        try write(game.appending(path: "Mods/Files/romfs/a"), "a")
        let env = [
            "NXPLAY_UPDATE": "current",
            "DM_ROMFS_OVERLAY": "\(game.path)/Mods/Files/romfs:\(mod.path)/romfs",
        ]
        func prepared() -> [String] {
            ((try? String(contentsOf: root.appending(path: "prepared"), encoding: .utf8)) ?? "")
                .split(separator: "\n").map(String.init)
        }

        let (status, output) = try nxplay([], environment: env)
        #expect(status == 0, "\(output)")
        #expect(output.contains("preparing Compass's code"), "\(output)")
        #expect(prepared() == [mod.path])
        #expect(try nxplay([], environment: env).0 == 0)
        #expect(prepared().count == 1)

        try write(repo.appending(path: "dm/tools/patch_nso.py"), "# the rewriter, changed\n")
        try git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qam", "rewriter")
        #expect(try nxplay([], environment: env).0 == 0)
        #expect(prepared().count == 2)
    }
}
