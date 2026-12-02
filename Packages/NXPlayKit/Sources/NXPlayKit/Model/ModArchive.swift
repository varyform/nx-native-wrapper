import Foundation

/// Add Mod from Archive… (issue #41): a .zip, .7z or .rar unpacked with macOS's tar (libarchive reads all three) into a
/// hidden folder of the game's Mods folder, checked, then moved into place by Library+ModArchive.swift. Nothing it
/// unpacks lands outside the Mods folder: tar refuses `..` itself, but it only strips an absolute path's slash, so one
/// refuses the whole archive before anything is unpacked; and anything unpacked that isn't a plain file or folder
/// refuses it after, a symbolic link above all (tar unpacks them, and the scan follows a link to a folder).
enum ModArchive {
    /// The unpack folders: hidden, so the scan skips them, and in the Mods folder, so the mods move into place on the
    /// same volume (the games folder may be on another disk than the temporary folder).
    static let stagingPrefix = ".nxplay-unpack-"
    static let fileExtensions = ["zip", "7z", "rar"]

    /// Whether a file dropped on the mods is one to add: an archive of a kind tar unpacks, by its name.
    static func isArchive(_ url: URL) -> Bool {
        url.isFileURL && fileExtensions.contains(url.pathExtension.lowercased())
    }

    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// A tool's exit status, output and errors.
    typealias Output = (code: Int32, output: String, errors: String)
    /// tar with these arguments; tests swap it to make it fail.
    typealias Run = @Sendable ([String]) async -> Output

    /// A mod in an unpacked archive: its folder there, the name it gets, its code plugins, wherever they sit, and its
    /// code patches.
    struct Mod: Equatable, Sendable {
        let folder: URL
        let name: String
        let plugins: [String]
        var patches: [String] = []
        /// It brings code: plugins that run in the game, or patches nxnative builds into it.
        var hasCode: Bool { !plugins.isEmpty || !patches.isEmpty }
    }

    /// An archive unpacked and checked, its mods waiting to move into place.
    struct Unpacked: Equatable, Sendable {
        /// The archive's file name.
        let archive: String
        let staging: URL
        let mods: [Mod]
        /// Several mods side by side are a pack of alternatives, which go in off.
        var isAlternatives: Bool { mods.count > 1 }
    }

    /// Add Mod from Archive… for a game, kept by the library so it outlives Game Settings: the unpacking goes on
    /// when the sheet closes.
    enum Status: Equatable, Sendable {
        case adding
        /// Its code plugins wait for a go-ahead.
        case confirming(Unpacked)
        /// How it went, when there's something to say.
        case done(title: String, message: String)
    }

    /// Unpacks an archive into an empty folder and finds its mods; throws why it's refused. The caller removes the
    /// folder either way.
    static func unpack(_ archive: URL, into staging: URL, titleID: String?, run: Run = { await tar($0) }) async throws
        -> [Mod]
    {
        let listing = await run(["-tf", archive.path])
        guard listing.code == 0 else { throw failure(listing) }
        // a name with a line break can only make this refuse an archive it needn't
        if listing.output.split(whereSeparator: \.isNewline).contains(where: { $0.hasPrefix("/") }) {
            throw Failure(message: "it has files with absolute paths, which could land outside the Mods folder.")
        }
        // no -P: tar refuses `..`, and won't unpack through a link
        let unpacked = await run(["-xf", archive.path, "-C", staging.path])
        guard unpacked.code == 0 else { throw failure(unpacked) }
        try checkTree(staging)
        // the Finder's zips carry a copy of each file's metadata, which would go in with a mod at the top
        try? FileManager.default.removeItem(at: staging.appending(path: "__MACOSX"))
        let name = archive.deletingPathExtension().lastPathComponent
        let found = mods(in: staging, archiveName: name, titleID: titleID)
        guard !found.isEmpty else {
            throw Failure(
                message:
                    "it has no romfs folder, no code plugins (exefs/subsdk\u{2026}) and no code patches (exefs_patches) in any of the layouts mods come in."
            )
        }
        return found
    }

    /// Everything unpacked is a plain file or folder: a link (a hard one too), a pipe or a device refuses the archive.
    static func checkTree(_ folder: URL) throws {
        var unreadable: URL?
        let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) { url, _ in
            unreadable = url
            return false
        }
        while let url = walk?.nextObject() as? URL {
            let path = relative(url, to: folder)
            var info = stat()
            // the path without a trailing slash: lstat would look through a link to a folder
            guard lstat(url.path, &info) == 0 else {
                throw Failure(message: "\(path) in it couldn\u{2019}t be read.")
            }
            switch info.st_mode & S_IFMT {
            case S_IFDIR: continue
            case S_IFREG where info.st_nlink == 1: continue
            case S_IFLNK:
                throw Failure(message: "it has a symbolic link, \(path), which could point outside the Mods folder.")
            case S_IFREG:
                throw Failure(message: "it has a hard link, \(path), which could share a file outside the Mods folder.")
            default: throw Failure(message: "it has \(path), which isn\u{2019}t a plain file or folder.")
            }
        }
        if let unreadable {
            throw Failure(message: "\(relative(unreadable, to: folder)) in it couldn\u{2019}t be read.")
        }
    }

    /// Where the mods are: the top when it's one, else down through a lone folder (an archive's wrapper), stopping at
    /// the first folders that are mods, several being a pack of alternatives. The top takes the archive's name; a
    /// folder keeps its own.
    static func mods(in staging: URL, archiveName: String, titleID: String?) -> [Mod] {
        var folder = staging
        while true {
            if GameMods.mod(folder, on: true, titleID: titleID).problem != .noRomFS {
                let name = folder == staging ? archiveName : folder.lastPathComponent
                return [
                    Mod(folder: folder, name: folderName(name), plugins: plugins(in: folder), patches: patches(in: folder))
                ]
            }
            let folders = GameScanner.children(of: folder)
                .filter { $0.lastPathComponent != "__MACOSX" && GameScanner.isDirectory($0) }
            let mods = folders.filter { GameMods.mod($0, on: true, titleID: titleID).problem != .noRomFS }
            if !mods.isEmpty {
                return mods.map(\.lastPathComponent)
                    .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
                    .map { name in
                        let mod = folder.appending(path: name, directoryHint: .isDirectory)
                        return Mod(
                            folder: mod, name: folderName(name), plugins: plugins(in: mod), patches: patches(in: mod))
                    }
            }
            guard folders.count == 1 else { return [] }
            folder = folders[0]
        }
    }

    /// Every code plugin in a mod, wherever it sits: which load depends on its layout and the game's title ID, and the
    /// go-ahead covers them all. `ExeFS` counts too: on a volume that ignores case, the host opens it as `exefs`.
    static func plugins(in folder: URL) -> [String] {
        guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey])
        else { return [] }
        return walk.compactMap { $0 as? URL }
            .filter {
                $0.deletingLastPathComponent().lastPathComponent.caseInsensitiveCompare("exefs") == .orderedSame
                    && GameMods.isPlugin($0)
            }
            .map { relative($0, to: folder) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// The code patch files (`*.ips`, `*.pchtxt`) where NX Play takes them (GameMods.patchFolders): since 2.11.0
    /// nxnative builds them into the game's code, so they ask for the same go-ahead as plugins.
    static func patches(in folder: URL) -> [String] {
        GameMods.patchFolders(in: folder).flatMap { GameScanner.children(of: $0) }
            .filter { ["ips", "pchtxt"].contains($0.pathExtension.lowercased()) }
            .map { relative($0, to: folder) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// A name the overlay takes: nxnative splits DM_ROMFS_OVERLAY at colons, and a leading dot would hide the folder.
    /// A tab or a line break would split the order file's line for it.
    static func folderName(_ name: String) -> String {
        var name = String(
            String.UnicodeScalarView(
                name.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) ? " " : $0 }))
        name = name.replacingOccurrences(of: ":", with: "-")
        while name.hasPrefix(".") { name.removeFirst() }
        name = name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Mod" : name
    }

    /// The Finder's way with a name that's taken in the folder: "Name 2", "Name 3"…; the names before it count too.
    static func uniqueNames(_ names: [String], in folder: URL) -> [String] {
        var given: [String] = []
        for name in names {
            var candidate = name, number = 2
            // lstat, not fileExists: a dangling link still takes its name
            while given.contains(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame })
                || (try? FileManager.default.attributesOfItem(atPath: folder.appending(path: candidate).path)) != nil
            {
                candidate = "\(name) \(number)"
                number += 1
            }
            given.append(candidate)
        }
        return given
    }

    /// Removes an unpack folder: tar keeps an archive's permissions, and a read-only folder in it would stop the
    /// removal, so each folder is made writable first (lstat: never through a link).
    static func remove(_ staging: URL) {
        func writable(_ url: URL) {
            var info = stat()
            guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else { return }
            chmod(url.path, info.st_mode | S_IRWXU)
        }
        writable(staging)
        let walk = FileManager.default.enumerator(at: staging, includingPropertiesForKeys: nil) { _, _ in true }
        while let url = walk?.nextObject() as? URL { writable(url) }
        try? FileManager.default.removeItem(at: staging)
    }

    /// The system's tar.
    static func tar(_ arguments: [String]) async -> Output {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/tar")
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        let output = Pipe(), errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        do { try process.run() } catch { return (-1, "", error.localizedDescription) }
        // both read at once: a pipe left full would stall tar
        let reader = errors.fileHandleForReading
        let errorText = Task.detached { String(decoding: reader.readDataToEndOfFile(), as: UTF8.self) }
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, text, await errorText.value)
    }

    /// tar's own words: a damaged or encrypted archive, a full disk, `..` in a path.
    private static func failure(_ result: Output) -> Failure {
        let lines = result.errors.split(whereSeparator: \.isNewline).map(String.init)
            .filter { !$0.hasSuffix("Error exit delayed from previous errors.") }
        let said = lines.prefix(4).joined(separator: "\n")
        return Failure(
            message: said.isEmpty
                ? "tar couldn\u{2019}t unpack it (exit \(result.code))." : "tar couldn\u{2019}t unpack it:\n\(said)")
    }

    private static func relative(_ url: URL, to folder: URL) -> String {
        let base = folder.standardizedFileURL.path, path = url.standardizedFileURL.path
        return path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : url.lastPathComponent
    }
}
