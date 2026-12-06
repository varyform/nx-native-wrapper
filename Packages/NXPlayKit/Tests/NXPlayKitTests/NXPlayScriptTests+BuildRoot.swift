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
