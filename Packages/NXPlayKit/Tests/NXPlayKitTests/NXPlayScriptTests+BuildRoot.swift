import Foundation
import Testing

/// New builds in a folder of their own (NXPLAY_BUILD_ROOT, nxnative's --build-root), each naming its game folder.
extension NXPlayScriptTests {
    var buildRoot: URL { root.appending(path: "Builds", directoryHint: .isDirectory) }

    /// nxnative's build with --build-root (from 2026-12-06): `<root>/<title ID>_build`, said in its work folder line.
    static let fakeRootBuild = """
        # takes --build-root, as nxplay checks before passing it
        import os, sys
        game, args = sys.argv[1], sys.argv[2:]
        if game.endswith('_build'): b = game
        elif '--work-dir' in args: b = args[args.index('--work-dir') + 1]
        elif '--build-root' in args: b = os.path.join(args[args.index('--build-root') + 1], '0100000000001000_build')
        else: b = os.path.join(game, '0100000000001000_build')
        for d in ('run', 'tools', 'patched_v0'): os.makedirs(os.path.join(b, d), exist_ok=True)
        host = os.path.join(b, 'tools/dmhost')
        open(host, 'w').write('#!/bin/sh\\necho "host ran"\\n'); os.chmod(host, 0o755)
        open(os.path.join(os.path.dirname(os.path.dirname(b)), 'built'), 'a').write(' '.join(args) + '\\n')
        print(f'work folder (extracted game files in extract/, kept for the next build): {b}')
        print('done: the game runs on the Mac with this command')
        print(f"cd '{b}/run' && '{host}' '{b}/patched_v0'")
        """

    func withRootBuilds() throws {
        try write(repo.appending(path: "scripts/build_ipa_from_nsp.py"), Self.fakeRootBuild)
        try FileManager.default.createDirectory(at: buildRoot, withIntermediateDirectories: true)
    }

    @Test func aNewBuildGoesToTheBuildFolderAndNamesItsGame() throws {
        try withRootBuilds()
        let env = ["NXPLAY_BUILD_ROOT": buildRoot.path]
        let (status, output) = try nxplay([], environment: env)
        #expect(status == 0, "\(output)")
        #expect(output.contains("host ran"))
        let built = buildRoot.appending(path: "0100000000001000_build")
        #expect(FileManager.default.fileExists(atPath: built.appending(path: "start_mac.sh").path))
        let named = try String(contentsOf: built.appending(path: "nxplay-game"), encoding: .utf8)
        #expect(named == game.path + "\n")
        #expect(!FileManager.default.fileExists(atPath: build.path))

        // played again: the build it has, without building
        let (again, second) = try nxplay([], environment: env)
        #expect(again == 0)
        #expect(second.contains("already built: \(built.path)/start_mac.sh"))
    }

    @Test func aGameWithABuildBesideItKeepsBuildingThere() throws {
        try withRootBuilds()
        try FileManager.default.createDirectory(
            at: build.appending(path: "extract"), withIntermediateDirectories: true)
        let (status, output) = try nxplay(["--rebuild"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(status == 0, "\(output)")
        let args = try String(contentsOf: root.appending(path: "built"), encoding: .utf8)
        #expect(!args.contains("--build-root"))
        #expect(FileManager.default.fileExists(atPath: build.appending(path: "start_mac.sh").path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: buildRoot.path).isEmpty)
    }

    @Test func anotherGamesBuildInTheBuildFolderIsntThisOnes() throws {
        try withRootBuilds()
        let other = buildRoot.appending(path: "0100000000001000_build")
        try write(other.appending(path: "nxplay-game"), root.appending(path: "Other").path + "\n")
        try write(other.appending(path: "start_mac.sh"), "#!/bin/sh\necho other\n")
        let (status, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(status == 0, "\(output)")
        #expect(!output.contains("already built"))
    }

    @Test func anNXNativeWithoutBuildRootBuildsBesideTheGame() throws {
        // the usual fake has no --build-root
        try FileManager.default.createDirectory(at: buildRoot, withIntermediateDirectories: true)
        let (status, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(status == 0, "\(output)")
        #expect(output.contains("has no --build-root"))
        #expect(FileManager.default.fileExists(atPath: build.appending(path: "start_mac.sh").path))
    }
}

/// Move Build to Build Folder (--move-build): the build beside the game, its Mac app and IPA go to the build folder.
extension NXPlayScriptTests {
    @Test func movesTheBuildAppAndIPAIntoTheBuildFolder() throws {
        try withRootBuilds()
        let home = root.appending(path: "home", directoryHint: .isDirectory)
        let env = ["NXPLAY_BUILD_ROOT": buildRoot.path, "HOME": home.path]
        let (built, out) = try nxplay(["--build-only"], environment: ["HOME": home.path])  // beside the game
        #expect(built == 0, "\(out)")
        try write(build.appending(path: "run/save/progress.bin"), "saved")
        let app = game.appending(path: "Game.app")
        try write(app.appending(path: "Contents/MacOS/dmhost"), "")
        try write(app.appending(path: "Contents/MacOS/nxnative"), "")
        for host in ["dmhost", "nxnative"] {
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: app.appending(path: "Contents/MacOS/\(host)").path)
        }
        try (["DMTitleID": "0100000000001000"] as NSDictionary).write(to: app.appending(path: "Contents/Info.plist"))
        try write(game.appending(path: "Game.ipa"), "ipa")

        let (status, output) = try nxplay(["--move-build"], environment: env)
        #expect(status == 0, "\(output)")
        let moved = buildRoot.appending(path: "0100000000001000_build")
        let fm = FileManager.default
        #expect(!fm.fileExists(atPath: build.path))
        #expect(try String(contentsOf: moved.appending(path: "run/save/progress.bin"), encoding: .utf8) == "saved")
        #expect(try String(contentsOf: moved.appending(path: "nxplay-game"), encoding: .utf8) == game.path + "\n")
        #expect(fm.fileExists(atPath: buildRoot.appending(path: "Game.app/Contents/MacOS/dmhost").path))
        #expect(
            try String(contentsOf: moved.appending(path: "nxplay-ipa"), encoding: .utf8)
                == buildRoot.appending(path: "Game.ipa").path + "\n")
        // the app's start from Finder plays the moved save
        let shared = try String(
            contentsOf: home.appending(path: "Library/Application Support/nxnative/0100000000001000/env.txt"),
            encoding: .utf8)
        #expect(shared.contains("DM_SAVE=\(moved.path)/run/save"))

        // the next play takes the moved build, its launcher's paths moved with it
        let (played, again) = try nxplay([], environment: env)
        #expect(played == 0, "\(again)")
        #expect(again.contains("already built: \(moved.path)/start_mac.sh"))
        #expect(again.contains("host ran"))
    }
}

/// Two copies of a game, a build folder whose drive is away, and a game with a build in both places.
extension NXPlayScriptTests {
    /// The build folder's 0100000000001000_build, made for another game folder.
    func othersRootBuild(_ other: String) throws -> URL {
        let theirs = buildRoot.appending(path: "0100000000001000_build", directoryHint: .isDirectory)
        try write(theirs.appending(path: "run/save/progress.bin"), "theirs")
        try write(theirs.appending(path: "nxplay-game"), root.appending(path: other).path + "\n")
        return theirs
    }

    @Test func aSecondCopyBuildsBesideItsFiles() throws {
        try withRootBuilds()
        try FileManager.default.createDirectory(at: root.appending(path: "Other"), withIntermediateDirectories: true)
        let theirs = try othersRootBuild("Other")
        try write(game.appending(path: "Game [0100000000001000][v0].nsp"), "game files")
        let (status, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(status == 0, "\(output)")
        #expect(output.contains("this one builds beside its files"))
        #expect(!(try String(contentsOf: root.appending(path: "built"), encoding: .utf8)).contains("--build-root"))
        #expect(try String(contentsOf: theirs.appending(path: "nxplay-game"), encoding: .utf8).hasSuffix("/Other\n"))
    }

    @Test func aSecondCopyWhoseNamesSayNoIDLeavesTheBuildToTheFirst() throws {
        try withRootBuilds()
        try FileManager.default.createDirectory(at: root.appending(path: "Other"), withIntermediateDirectories: true)
        let theirs = try othersRootBuild("Other")
        let (_, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(output.contains("leaves it that game's"))
        #expect(try String(contentsOf: theirs.appending(path: "nxplay-game"), encoding: .utf8).hasSuffix("/Other\n"))
    }

    @Test func aRenamedGameTakesItsBuildBack() throws {
        try withRootBuilds()
        let theirs = try othersRootBuild("Old Name")  // gone from a games folder that is there
        let (status, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(status == 0, "\(output)")
        #expect(try String(contentsOf: theirs.appending(path: "nxplay-game"), encoding: .utf8) == game.path + "\n")
        #expect(try String(contentsOf: theirs.appending(path: "run/save/progress.bin"), encoding: .utf8) == "theirs")
    }

    @Test func aMissingBuildFolderBuildsNothingNew() throws {
        try withRootBuilds()
        let away = root.appending(path: "Unplugged/Builds").path
        let (status, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": away])
        #expect(status != 0)
        #expect(output.contains("connect its drive"))
        #expect(!FileManager.default.fileExists(atPath: build.path))

        // one built beside the game still plays
        let (built, _) = try nxplay(["--build-only"])
        #expect(built == 0)
        let (played, again) = try nxplay([], environment: ["NXPLAY_BUILD_ROOT": away])
        #expect(played == 0, "\(again)")
        #expect(again.contains("host ran"))
    }

    @Test func theBuildFolderBuildPlaysThoughTheOtherIsNewer() throws {
        try withRootBuilds()
        let (built, out) = try nxplay(["--build-only"])  // beside the game
        #expect(built == 0, "\(out)")
        let away = buildRoot.appending(path: "0100000000001000_build", directoryHint: .isDirectory)
        try FileManager.default.copyItem(at: build, to: away)
        try write(away.appending(path: "nxplay-game"), game.path + "\n")
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -3600)],
            ofItemAtPath: away.appending(path: "start_mac.sh").path)
        let (played, output) = try nxplay([], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(played == 0, "\(output)")
        #expect(output.contains("already built: \(away.path)/start_mac.sh"))
    }
}

/// A build folder set before: its games play and rebuild there until Move Build takes them to the folder set now, or
/// back beside the game with none set.
extension NXPlayScriptTests {
    var oldRoot: URL { root.appending(path: "Old", directoryHint: .isDirectory) }

    /// The game built into the old build folder, with a save, a Mac app and an IPA there.
    func builtInOldRoot() throws -> URL {
        try withRootBuilds()
        try FileManager.default.createDirectory(at: oldRoot, withIntermediateDirectories: true)
        let (status, output) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": oldRoot.path])
        #expect(status == 0, "\(output)")
        let built = oldRoot.appending(path: "0100000000001000_build", directoryHint: .isDirectory)
        try write(built.appending(path: "run/save/progress.bin"), "saved")
        let app = oldRoot.appending(path: "Game.app")
        for host in ["dmhost", "nxnative"] {
            try write(app.appending(path: "Contents/MacOS/\(host)"), "")
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: app.appending(path: "Contents/MacOS/\(host)").path)
        }
        try (["DMTitleID": "0100000000001000"] as NSDictionary).write(to: app.appending(path: "Contents/Info.plist"))
        try write(oldRoot.appending(path: "Game.ipa"), "ipa")
        try write(built.appending(path: "nxplay-ipa"), oldRoot.appending(path: "Game.ipa").path + "\n")
        return built
    }

    @Test func aFormerBuildFolderPlaysAndRebuildsInPlace() throws {
        let built = try builtInOldRoot()
        let env = ["NXPLAY_BUILD_ROOT": buildRoot.path, "NXPLAY_FORMER_BUILD_ROOTS": "/nowhere\n" + oldRoot.path]
        let (played, output) = try nxplay([], environment: env)
        #expect(played == 0, "\(output)")
        #expect(output.contains("already built: \(built.path)/start_mac.sh"))
        let (rebuilt, again) = try nxplay(["--rebuild", "--build-only"], environment: env)
        #expect(rebuilt == 0, "\(again)")
        let args = try String(contentsOf: root.appending(path: "built"), encoding: .utf8)
        #expect(args.contains("--work-dir \(built.path)"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: buildRoot.path).isEmpty)
        #expect(try String(contentsOf: built.appending(path: "run/save/progress.bin"), encoding: .utf8) == "saved")
    }

    @Test func movesFromAFormerBuildFolderToTheOneSetNow() throws {
        _ = try builtInOldRoot()
        let home = root.appending(path: "home", directoryHint: .isDirectory)
        let env = [
            "NXPLAY_BUILD_ROOT": buildRoot.path, "NXPLAY_FORMER_BUILD_ROOTS": oldRoot.path, "HOME": home.path,
        ]
        let (status, output) = try nxplay(["--move-build"], environment: env)
        #expect(status == 0, "\(output)")
        let moved = buildRoot.appending(path: "0100000000001000_build")
        let fm = FileManager.default
        #expect(try String(contentsOf: moved.appending(path: "run/save/progress.bin"), encoding: .utf8) == "saved")
        #expect(try String(contentsOf: moved.appending(path: "nxplay-game"), encoding: .utf8) == game.path + "\n")
        #expect(fm.fileExists(atPath: buildRoot.appending(path: "Game.app/Contents/MacOS/dmhost").path))
        #expect(
            try String(contentsOf: moved.appending(path: "nxplay-ipa"), encoding: .utf8)
                == buildRoot.appending(path: "Game.ipa").path + "\n")
        #expect(try fm.contentsOfDirectory(atPath: oldRoot.path).filter { $0 != "built" }.isEmpty)
    }

    @Test func movesBackBesideTheGameWithNoBuildFolderSet() throws {
        _ = try builtInOldRoot()
        let home = root.appending(path: "home", directoryHint: .isDirectory)
        let env = ["NXPLAY_BUILD_ROOT": "", "NXPLAY_FORMER_BUILD_ROOTS": oldRoot.path, "HOME": home.path]
        let (status, output) = try nxplay(["--move-build"], environment: env)
        #expect(status == 0, "\(output)")
        let fm = FileManager.default
        #expect(try String(contentsOf: build.appending(path: "run/save/progress.bin"), encoding: .utf8) == "saved")
        #expect(!fm.fileExists(atPath: build.appending(path: "nxplay-game").path))
        #expect(!fm.fileExists(atPath: build.appending(path: "nxplay-ipa").path))
        #expect(fm.fileExists(atPath: game.appending(path: "Game.app/Contents/MacOS/dmhost").path))
        #expect(fm.fileExists(atPath: game.appending(path: "Game.ipa").path))

        // and plays from there, the former folder empty
        let (played, again) = try nxplay([], environment: ["HOME": home.path])
        #expect(played == 0, "\(again)")
        #expect(again.contains("already built: \(build.path)/start_mac.sh"))
    }
}

/// A build that stops before nxnative names its work folder (in the survey) still names its game, so a stopped
/// first build isn't left in the build folder as no game's.
extension NXPlayScriptTests {
    @Test func aStoppedBuildStillNamesItsGame() throws {
        try write(
            repo.appending(path: "scripts/build_ipa_from_nsp.py"),
            """
            # takes --build-root
            import os, sys
            args = sys.argv[2:]
            b = os.path.join(args[args.index('--build-root') + 1], '0100000000001000_build')
            os.makedirs(os.path.join(b, 'extract'), exist_ok=True)
            print('survey: stopped')
            sys.exit(1)
            """)
        try FileManager.default.createDirectory(at: buildRoot, withIntermediateDirectories: true)
        let (status, _) = try nxplay(["--build-only"], environment: ["NXPLAY_BUILD_ROOT": buildRoot.path])
        #expect(status != 0)
        let named = buildRoot.appending(path: "0100000000001000_build/nxplay-game")
        #expect(try String(contentsOf: named, encoding: .utf8) == game.path + "\n")
    }
}
