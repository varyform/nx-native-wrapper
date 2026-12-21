import Foundation

/// What the library knows of a game only from its build: its icon and its control data (name, version, languages).
/// Free Up Space copies them into `<title ID>_build/nxplay-details` before it deletes the build, so the game keeps its
/// name and icon until it's built again. Beside the saves, not in NX Play's own folder: they follow a game that is
/// moved or shared with another Mac, and Remove Game takes them along.
enum GameDetails {
    static let folderName = "nxplay-details"
    static let icon = "icon.jpg"
    static let control = "control.nacp"

    static func folder(in build: URL) -> URL {
        build.appending(path: folderName, directoryHint: .isDirectory)
    }

    static func file(_ name: String, in build: URL) -> URL? {
        let file = folder(in: build).appending(path: name)
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    /// A build that extracted nothing leaves what an earlier one had.
    static func remember(_ build: URL) throws {
        let fm = FileManager.default
        for name in [icon, control] {
            guard let source = GameScanner.extracted(name, in: build) else { continue }
            let folder = folder(in: build), kept = folder.appending(path: name)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            if fm.fileExists(atPath: kept.path) { try fm.removeItem(at: kept) }
            try fm.copyItem(at: source, to: kept)
        }
    }
}
