import Foundation

/// Build folders set before the one set now (or before it was cleared): their builds hold saves, so changing the
/// setting doesn't drop them from the library. Their games play from them, and rebuild there, until Move Build takes
/// them to the build folder set now, or back beside their games when it's empty; a folder goes from the list once no
/// build there names a game, or when the player forgets it.
extension Library {
    /// The former build folders, connected now.
    var formerBuildRoots: [URL] {
        let now = buildRootSet.map(BuildRoot.key)
        return formerBuildRootPaths.map(Self.buildRootURL).filter {
            GameScanner.isDirectory($0) && BuildRoot.key($0) != now
        }
    }

    /// Where the library looks for builds that aren't beside their games: the build folder first.
    var scannedBuildRoots: [URL] { [buildRoot].compactMap(\.self) + formerBuildRoots }

    /// nxplay's NXPLAY_FORMER_BUILD_ROOTS: one per line, as a path may hold any other character.
    var formerBuildRootsEnvironment: String? {
        formerBuildRoots.isEmpty ? nil : formerBuildRoots.map(\.path).joined(separator: "\n")
    }

    /// Once the build folder setting stops changing (Settings › General): the folder it had, if builds there name
    /// games, becomes a former one; the one it has now is one no longer.
    public func settleBuildRoot() {
        let old = settledBuildRootPath
        settledBuildRootPath = buildRootPath
        let now = buildRootPath.isEmpty ? nil : BuildRoot.key(Self.buildRootURL(buildRootPath))
        var paths = formerBuildRootPaths.filter { BuildRoot.key(Self.buildRootURL($0)) != now }
        let oldFolder = Self.buildRootURL(old)
        if !old.isEmpty, BuildRoot.key(oldFolder) != now, !paths.contains(old), !BuildRoot(oldFolder).isEmpty {
            paths.append(old)
        }
        if paths != formerBuildRootPaths { formerBuildRootPaths = paths }
    }

    /// A former folder whose builds all moved (or went) leaves the list; one whose drive is away stays.
    func pruneFormerBuildRoots() {
        let kept = formerBuildRootPaths.filter {
            let folder = Self.buildRootURL($0)
            return !GameScanner.isDirectory(folder) || !BuildRoot(folder).isEmpty
        }
        if kept != formerBuildRootPaths { formerBuildRootPaths = kept }
    }

    /// The builds there stay, out of the library: the player's choice in Settings.
    public func forgetFormerBuildRoot(_ path: String) {
        activity.record(.you, "Forget Build Folder", detail: path)
        formerBuildRootPaths.removeAll { $0 == path }
        refreshInBackground()
    }

    /// The games whose build is in a former build folder.
    public func gamesWithBuilds(in path: String) -> [Game] {
        let key = BuildRoot.key(Self.buildRootURL(path))
        return games.filter { game in
            game.buildFolder.map { BuildRoot.key($0.deletingLastPathComponent()) == key } ?? false
        }
    }

    /// Whether the build is in a former build folder.
    func isInFormerBuildRoot(_ build: URL) -> Bool {
        let parent = BuildRoot.key(build.deletingLastPathComponent())
        return formerBuildRoots.contains { BuildRoot.key($0) == parent }
    }

    static func buildRootURL(_ path: String) -> URL {
        URL(filePath: (path as NSString).expandingTildeInPath, directoryHint: .isDirectory)
    }
}
