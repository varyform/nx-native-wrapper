import Foundation

/// Free Up Space's "Not one game's" in the build folders (BuildRoot): builds no game names any more (its folder
/// removed in Finder, or a first build stopped before nxplay named it), and the Mac apps, IPAs and surveys of no
/// game's build. A build naming a folder that is still there (a games folder no longer in Settings) or one on a drive
/// that isn't connected is some game's, and stays out. A build goes as a game's does, its saves and cheats staying.
extension CleanupScanner {
    static func orphans(in roots: [URL], games: [Game], busy: Bool) -> [CleanupFile] {
        let owned = Set(games.flatMap(\.awayFiles).map(BuildRoot.key))
        let blocked = busy ? "Wait until the builds and games running end." : nil
        var files: [CleanupFile] = []
        for root in roots {
            let children = GameScanner.children(of: root)
            let builds = children.filter(GameScanner.isBuildFolder)
            let orphanBuilds = builds.filter { build in
                guard !owned.contains(BuildRoot.key(build)) else { return false }
                guard let game = BuildRoot.game(of: build) else { return true }
                return !FileManager.default.fileExists(atPath: game.path)
                    && GameScanner.isDirectory(game.deletingLastPathComponent())
            }
            let kept = builds.filter { !orphanBuilds.contains($0) }
            let keptIDs = Set(kept.map { String($0.lastPathComponent.dropLast("_build".count)).uppercased() })
            let keptIPAs = Set(kept.compactMap(BuildRoot.ipa(of:)).map(BuildRoot.key))
            func file(_ url: URL, _ role: CleanupFile.Role) -> CleanupFile {
                CleanupFile(url: url, size: 0, measuring: true, role: role, blocked: blocked)
            }
            for build in orphanBuilds where !buildContents(build).isEmpty {
                files.append(file(build, .build))
            }
            for child in children where !owned.contains(BuildRoot.key(child)) {
                let name = child.lastPathComponent
                if GameScanner.isMacApp(child) {
                    if let id = BuildRoot.titleID(ofApp: child), keptIDs.contains(id) { continue }
                    files.append(file(child, .macApp))
                } else if child.pathExtension.lowercased() == "ipa" {
                    if !keptIPAs.contains(BuildRoot.key(child)) { files.append(file(child, .ipa)) }
                } else if name.hasSuffix("_survey") {
                    if !keptIDs.contains(String(name.dropLast("_survey".count)).uppercased()) {
                        files.append(file(child, .leftover))
                    }
                } else if name.hasSuffix(".moving") || name.hasSuffix(".removing") {
                    files.append(file(child, .leftover))  // nxplay --move-build's, stopped
                }
            }
        }
        return files
    }
}
