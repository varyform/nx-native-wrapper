import Foundation

/// Settings › Saves › Save folder (issue #47): where the saves go of games whose build is on a drive that can't keep
/// them. nxnative commits a save by cloning its folder, which takes APFS, so a game built on exFAT or a network share
/// plays without its progress being kept. Each game has a folder of its own there, `<title ID>/save`, with what
/// nxnative keeps beside a save.
enum SavePlace {
    static func save(in root: URL, titleID: String) -> URL {
        root.appending(path: "\(titleID.uppercased())/save", directoryHint: .isDirectory)
    }

    /// Whether the drive clones files (APFS); for a folder not made yet, the nearest one above it.
    static func clones(_ folder: URL) -> Bool {
        var at = folder.resolvingSymlinksInPath()
        while at.path != "/", !FileManager.default.fileExists(atPath: at.path) { at.deleteLastPathComponent() }
        return (try? at.resourceValues(forKeys: [.volumeSupportsFileCloningKey]))?.volumeSupportsFileCloning ?? false
    }

    /// Why saves can't go in the folder; nil when they can.
    static func problem(_ root: URL) -> String? {
        let fix = "or choose another folder in Settings \u{203A} Saves."
        if !GameScanner.isDirectory(root) {
            return "The save folder \(root.path) isn\u{2019}t there. Connect its drive, \(fix)"
        }
        if !clones(root) {
            return "The save folder \(root.path) isn\u{2019}t on an APFS drive, which saves need. Move it to one, \(fix)"
        }
        if !FileManager.default.isWritableFile(atPath: root.path) {
            return "NX Play can\u{2019}t write to the save folder \(root.path). Allow it in Finder\u{2019}s Get Info, \(fix)"
        }
        return nil
    }

    /// The save and everything that goes with it: the files SaveSet has, and each folder's capacity record, cloud sync
    /// record and unfinished cloud pull (save_sync.c), without which the cloud's save would look changed.
    static func parts(of save: URL) -> [URL] {
        let name = save.lastPathComponent
        let names = Set(
            SaveSet.folderSuffixes.flatMap { folder in ["", ".size", ".sync", ".pull"].map { name + folder + $0 } }
                + [name + SaveSet.registrySuffix])
        return GameScanner.children(of: save.deletingLastPathComponent()).filter { names.contains($0.lastPathComponent) }
    }

    /// Copies a save to its new place; the old one stays as it was. What the new place had goes into its
    /// `save-backups` first. All copied before anything is replaced, and put back when that fails halfway.
    static func copy(_ from: URL, to: URL, now: Date = .now) throws {
        let fm = FileManager.default
        let folder = to.deletingLastPathComponent()
        let staging = folder.appending(path: ".nxplay-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }
        for part in parts(of: from) {
            try fm.copyItem(at: part, to: staging.appending(path: part.lastPathComponent))
        }
        let replaced = parts(of: to)
        let stamp = now.formatted(.iso8601.year().month().day().dateSeparator(.dash).time(includingFractionalSeconds: false).timeSeparator(.omitted))
        let backup = folder.appending(path: "save-backups/\(stamp) replaced", directoryHint: .isDirectory)
        var moved: [(from: URL, to: URL)] = []
        do {
            if !replaced.isEmpty { try fm.createDirectory(at: backup, withIntermediateDirectories: true) }
            let steps =
                replaced.map { ($0, backup.appending(path: $0.lastPathComponent)) }
                + GameScanner.children(of: staging).map { ($0, folder.appending(path: $0.lastPathComponent)) }
            for (source, target) in steps {
                try fm.moveItem(at: source, to: target)
                moved.append((source, target))
            }
        } catch {
            for step in moved.reversed() { try? fm.moveItem(at: step.to, to: step.from) }
            throw error
        }
    }
}
