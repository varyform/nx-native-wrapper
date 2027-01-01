import Foundation

/// The nxnative commit a build was made with: its launcher records the tree (nxplay's "# nxnative tree" line), which
/// the checkout's history maps back to a commit.
public struct BuiltWith: Equatable, Sendable {
    public let hash: String
    /// The commit's date, as git gives it (YYYY-MM-DD).
    public let date: String

    /// Nil when the tree isn't in the checkout's recent history (a build made with another checkout or a branch since
    /// deleted); `scan` bounds the walk, as each commit is a line.
    static func find(repo: URL, build: URL, scan: Int = 5000) -> BuiltWith? {
        guard let tree = ProfileNews.builtTree(build), !tree.isEmpty,
            let log = ProfileNews.git(repo, ["log", "--all", "--format=%T %h %cs", "-n", String(scan)])
        else { return nil }
        for line in log.split(separator: "\n") {
            let parts = line.split(separator: " ")
            if parts.count == 3, parts[0] == tree { return BuiltWith(hash: String(parts[1]), date: String(parts[2])) }
        }
        return nil
    }
}

/// Game › Get Info (⌘I): what's known about a game, what it takes on disk, and nxnative's notes on it.
extension Library {
    /// The sizes, walked off the main thread.
    public func measureSizes(of game: Game) async -> GameSizes {
        let save = save(of: game)
        return await Task.detached { GameSizes.measure(game, save: save, installCopies: DeviceInstallCopies.folder) }.value
    }

    /// The nxnative commit the game's build was made with, nil without a build or when it can't be told.
    public func builtWith(_ game: Game) async -> BuiltWith? {
        guard let build = game.buildFolder else { return nil }
        let repo = URL(filePath: nxnativeRepo(for: game), directoryHint: .isDirectory)
        return await Task.detached { BuiltWith.find(repo: repo, build: build) }.value
    }
}
