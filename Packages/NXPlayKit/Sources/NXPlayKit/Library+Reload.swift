import Foundation
import Synchronization

/// What the library reads from the disk: the games in its folders, nxnative's profiles for them and the settings lists
/// their builds wrote. Coming back to NX Play reads it all again, and with a few hundred games that took the main
/// thread a second on every switch to the app; so that read runs in the background (Library.refreshInBackground).
struct LibraryDisk: Sendable {
    let games: [Game]
    let ownRepos: [Game.ID: URL]
    let profiles: [Game.ID: GameProfile]
    /// As the builds wrote them, without NX Play's Frame rate row (Library.withFrameRateTrials).
    let lists: [Game.ID: LauncherSettings]

    static func read(roots: [URL], repo: URL, buildRoots: [URL] = []) -> LibraryDisk {
        let games = GameScanner.scan(roots: roots, buildRoots: buildRoots)
        let own = Library.ownRepos(of: games)
        return LibraryDisk(
            games: games, ownRepos: own, profiles: Library.gameProfiles(of: games, repo: repo, own: own),
            lists: settingsLists(of: games))
    }

    static func settingsLists(of games: [Game]) -> [Game.ID: LauncherSettings] {
        Dictionary(
            games.compactMap { game in settingsList(of: game).map { (game.id, $0) } }, uniquingKeysWith: { a, _ in a })
    }

    /// The list nxplay wrote beside the game's build; nil before its first build.
    static func settingsList(of game: Game) -> LauncherSettings? {
        game.buildFolder.flatMap { read($0.appending(path: LauncherSettings.fileName)) }
    }

    /// Rows NX Play sets itself on every play, from its own settings: a game's row would show a choice the play then
    /// overrides. Controllers in the background (nxnative from 2026-12-04 on) is Settings › Controllers' toggle, and
    /// Keyboard mode (2026-12-05 on) its Players.
    static let setByNXPlay: Set<String> = ["DM_PAD_BACKGROUND", "DM_KBD_PLAYER"]

    private struct Parsed {
        let modified: Date
        let size: Int
        let list: LauncherSettings?
    }

    /// The lists by file, read again only when a build rewrote one: parsing every game's list was most of a read.
    private static let parsed = Mutex<[String: Parsed]>([:])

    private static func read(_ file: URL) -> LauncherSettings? {
        guard let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
            let modified = values.contentModificationDate, let size = values.fileSize
        else { return nil }
        if let known = parsed.withLock({ $0[file.path] }), known.modified == modified, known.size == size {
            return known.list
        }
        let list = LauncherSettings.read(file).map {
            LauncherSettings(titleID: $0.titleID, settings: $0.settings.filter { !setByNXPlay.contains($0.env) })
        }
        parsed.withLock { $0[file.path] = Parsed(modified: modified, size: size, list: list) }
        return list
    }
}

extension Library {
    /// Reads the games from the disk away from the main thread, then shows what changed. A read started later, here
    /// or by refresh(), wins over this one.
    public func refreshInBackground() {
        let start = Date.now
        diskGeneration += 1
        let mine = diskGeneration
        let roots = roots
        let repo = repoURL
        pruneFormerBuildRoots()
        let buildRoots = scannedBuildRoots
        Task {
            let disk = await Task.detached(priority: .userInitiated) {
                LibraryDisk.read(roots: roots, repo: repo, buildRoots: buildRoots)
            }.value
            guard mine == diskGeneration else { return }
            let before = games
            apply(disk)
            logRead(since: start, before: before)
        }
    }
}
