import Foundation

/// New builds in a folder of this Mac's own instead of beside each game (nxnative's --build-root, from 2026-12-06):
/// games on a big, slow or shared drive build and play from the fast internal one. Each build there names its game
/// folder in its `nxplay-game` file (BuildRoot); a game that has a build in its own folder keeps building there.
extension Library {
    /// The folder for new builds; nil puts them in the game folder, also while the one set won't do.
    public var buildRoot: URL? {
        guard !buildRootPath.isEmpty, buildRootProblem(buildRootPath) == nil else { return nil }
        return URL(filePath: (buildRootPath as NSString).expandingTildeInPath, directoryHint: .isDirectory)
    }

    /// Whether the checkout's build script takes --build-root.
    public var offersBuildRoot: Bool {
        let script = repoURL.appending(path: "scripts/build_ipa_from_nsp.py")
        return (try? String(contentsOf: script, encoding: .utf8))?.contains("--build-root") == true
    }

    /// Whether the game's build can go to the build folder (Move Build to Build Folder): one beside the game, not linked
    /// from elsewhere, while nothing runs for it.
    public func canMoveBuild(_ game: Game) -> Bool {
        guard buildRoot != nil, let build = game.buildFolder else { return false }
        return GameRemoval.isInside(build, game.folder) && !GameScanner.isSymbolicLink(build) && !isBusy(game)
    }

    /// The build, its Mac app and IPAs into the build folder (nxplay --move-build): a job, one game after another,
    /// with its log and Cancel, as a copy from another drive can take a while.
    public func moveBuild(_ game: Game, select: Bool = true) { run(.moveBuild, game, select: select) }

    /// The games whose builds are still beside them.
    public var gamesWithBuildsBeside: [Game] { games.filter(canMoveBuild) }

    /// What's wrong with a folder for the builds; nil when it will do. Not a games folder or one inside one, whose
    /// builds would show as games, nor one holding a games folder.
    public func buildRootProblem(_ path: String) -> String? {
        let folder = URL(filePath: (path as NSString).expandingTildeInPath, directoryHint: .isDirectory)
        guard GameScanner.isDirectory(folder) else { return "There\u{2019}s no such folder." }
        let mine = folder.standardizedFileURL.resolvingSymlinksInPath().path + "/"
        for root in roots {
            let games = root.standardizedFileURL.resolvingSymlinksInPath().path + "/"
            if mine.hasPrefix(games) || games.hasPrefix(mine) {
                return "It can\u{2019}t be a games folder, inside one or hold one."
            }
        }
        return nil
    }
}
