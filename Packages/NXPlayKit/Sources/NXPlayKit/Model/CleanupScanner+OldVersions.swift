import Foundation

extension CleanupScanner {
    /// `<id>_build/extract/v<N>` of the updates a newer one replaced, each a full copy of the game: nxnative extracts
    /// a new update beside the old ones and removes none. A build uses one version, the newest (since 2026-11-28 no
    /// profile's shaders need another), so these are read by nothing. Only the ones older than what the launcher
    /// starts: a newer one is from a build that hasn't finished. Not the image of an IPA made without its game files,
    /// which still has to be copied to the device.
    static func oldVersions(of build: URL) -> [URL] {
        guard
            let launcher = try? String(
                contentsOf: build.appending(path: GameScanner.launcherName), encoding: .utf8)
        else { return [] }
        let used = launcher.matches(of: /\/extract\/v(\d+)\/RomFS\.img/).compactMap { Int($0.1) }
        guard let oldest = used.min() else { return [] }
        let ipa = GameScanner.ipaGameFiles(in: build)?.deletingLastPathComponent().lastPathComponent
        return GameScanner.children(of: build.appending(path: "extract", directoryHint: .isDirectory))
            .compactMap { folder -> (Int, URL)? in
                let name = folder.lastPathComponent
                guard let match = name.wholeMatch(of: /v(\d+)/), let version = Int(match.1), version < oldest,
                    name != ipa, GameScanner.isDirectory(folder)
                else { return nil }
                return (version, folder)
            }
            .sorted { $0.0 < $1.0 }
            .map(\.1)
    }
}
