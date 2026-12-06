import Foundation

/// New builds in a folder of this Mac's own instead of beside each game (nxnative's --build-root, from 2026-12-06):
/// games on a big, slow or shared drive build and play from the fast internal one. Each build there names its game
/// folder in its `nxplay-game` file (BuildRoot); a game that has a build in its own folder keeps building there.
extension Library {
    /// The folder for new builds, there now; nil puts them in the game folder, also while the one set won't do.
    public var buildRoot: URL? {
        guard !buildRootPath.isEmpty, buildRootProblem(buildRootPath) == nil else { return nil }
        return Self.folder(buildRootPath)
    }

    /// The folder set for new builds, connected or not: nxplay gets it even while its drive is away, so a game whose
    /// build is there isn't built anew, with an empty save, in its game folder (nxplay asks for the drive instead).
    var buildRootSet: URL? {
        guard !buildRootPath.isEmpty, buildRootConflict(buildRootPath) == nil else { return nil }
        return Self.folder(buildRootPath)
    }

    /// Whether the folder set isn't there now (its drive disconnected).
    public var buildRootIsMissing: Bool {
        buildRootSet.map { !GameScanner.isDirectory($0) } ?? false
    }

    private static func folder(_ path: String) -> URL { buildRootURL(path) }

    /// Whether the checkout's build script takes --build-root.
    public var offersBuildRoot: Bool {
        let script = repoURL.appending(path: "scripts/build_ipa_from_nsp.py")
        return (try? String(contentsOf: script, encoding: .utf8))?.contains("--build-root") == true
    }

    /// Whether this Mac builds the game into its game folder: with no build folder set, or for a game whose build is
    /// beside it (nxplay's place_build). `environment`: a job's, which may leave the build folder out.
    func buildsIntoGameFolder(_ game: Game) -> Bool {
        buildsIntoGameFolder(["NXPLAY_BUILD_ROOT": buildRootSet?.path].compactMapValues(\.self), game)
    }

    func buildsIntoGameFolder(_ environment: [String: String], _ game: Game) -> Bool {
        guard environment["NXPLAY_BUILD_ROOT"] != nil else { return true }
        return game.buildFolder.map { GameRemoval.isInside($0, game.folder) } ?? false
    }

    /// Whether the game's build can move (Move Build): to the build folder from beside the game (not one linked from
    /// elsewhere), or from a former build folder to the one set now, or back beside the game with none set; while
    /// nothing runs for it, and not while the build folder's drive is away.
    public func canMoveBuild(_ game: Game) -> Bool {
        guard let build = game.buildFolder, !isBusy(game), !buildRootIsMissing else { return false }
        if isInFormerBuildRoot(build) { return true }
        return buildRoot != nil && GameRemoval.isInside(build, game.folder) && !GameScanner.isSymbolicLink(build)
    }

    /// The build, its Mac app and IPAs into the build folder, or back beside the game (nxplay --move-build): a job,
    /// one game after another, with its log and Cancel, as a copy from another drive can take a while.
    public func moveBuild(_ game: Game, select: Bool = true) { run(.moveBuild, game, select: select) }

    /// The games whose builds are still beside them.
    public var gamesWithBuildsBeside: [Game] {
        guard buildRoot != nil else { return [] }
        return games.filter {
            canMoveBuild($0) && $0.buildFolder.map { GameRemoval.isInside($0, $0.deletingLastPathComponent()) } == true
                && !isInFormerBuildRoot($0.buildFolder!)
        }
    }

    /// What's wrong with a folder for the builds; nil when it will do.
    public func buildRootProblem(_ path: String) -> String? {
        if let conflict = buildRootConflict(path) { return conflict }
        guard GameScanner.isDirectory(Self.folder(path)) else {
            return "It isn\u{2019}t there: is its drive connected? Until it is, games built there can\u{2019}t play, and new builds wait for it."
        }
        return nil
    }

    /// Where a folder for the builds can never be: a games folder or one inside one, whose builds would show as games,
    /// one holding a games folder, or inside NX Play's own folder, which Uninstall deletes with everything in it.
    func buildRootConflict(_ path: String, appHome: URL = AppHome.folder) -> String? {
        func key(_ url: URL) -> String { url.standardizedFileURL.resolvingSymlinksInPath().path + "/" }
        let mine = key(Self.folder(path))
        for root in roots {
            let games = key(root)
            if mine.hasPrefix(games) || games.hasPrefix(mine) {
                return "It can\u{2019}t be a games folder, inside one or hold one."
            }
        }
        let home = key(appHome)
        if mine.hasPrefix(home) {
            return "It can\u{2019}t be inside NX Play\u{2019}s own folder: uninstalling NX Play deletes that."
        }
        return nil
    }
}
