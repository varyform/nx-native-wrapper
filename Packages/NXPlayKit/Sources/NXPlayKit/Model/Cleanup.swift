import Foundation
import Observation

/// What Tools › Free Up Space can delete.
public enum CleanupKind: String, CaseIterable, Identifiable, Sendable {
    /// A game's NSP / NSZ / XCI / XCZ / NUP files, and the NSPs a build before nxnative's 2026-12-18
    /// converted from NSZ (`<id>_build/nsp`).
    case gameFiles
    /// `<id>_build` without its saves, its converted NSPs or its Xcode build: the extracted and built game, which
    /// Extract builds again from the game files.
    case builds
    /// `<id>_build/shader/cache/cas-<chain>.db` (`cas.db` before nxnative's 2026-11-15): the shader build's compile
    /// cache, the Metal compiles of the current shader chain. Playing doesn't read it; a rebuild compiles from it.
    case shaderCaches
    /// `<id>_build/obsolete`: what nxnative's builds and runs no longer use (old shader libraries, the compile caches of
    /// other chain versions, pipeline archive files no pipeline was taken from), moved there rather than deleted. A
    /// successful build empties what earlier ones put there but keeps its own until the next; deleting it costs
    /// nothing (nxnative's docs/development.md). And the extracted game of updates a newer one replaced
    /// (`<id>_build/extract/v<N>`, CleanupScanner.oldVersions).
    case obsolete
    case ipas
    /// `<id>_build/xcode-derived-data`: Install on Device's build, a full copy of the game.
    case xcodeBuilds
    /// The copies of a game's app that Apple's device service keeps on this Mac for its next Install on Device, all
    /// devices and builds of it (DeviceInstallCopies): seen only with Full Disk Access.
    case installCopies
    /// `<game name>.app` that Make Mac App packed into the game folder, with nxnative's `<name>.app.key` beside it.
    case macApps
    /// Metal's compiler state that games' pipeline capture leaves in the user cache folder (MetalLeftovers): not one
    /// game's, listed apart.
    case metalState
    /// In a build folder (BuildRoot), what no game has any more: a survey, or the part a stopped move left.
    case leftovers

    public var id: String { rawValue }
}

public struct CleanupFile: Identifiable, Hashable, Sendable {
    public enum Role: Hashable, Sendable {
        case original
        /// An NSP the build decompressed from an NSZ and kept (before nxnative's 2026-12-18; its next build removes it).
        case converted
        /// A game's build folder, what `buildContents` lists of it.
        case build
        case shaderCache
        case obsolete
        /// `<id>_build/extract/v<N>` of an update a newer one replaced.
        case oldVersion
        case ipa
        case xcodeBuild
        /// `AppInstallationBinaryDeltas/org.nxnative.<team>.<title ID>`.
        case installCopies
        case macApp
        /// `com.apple.gpuarchiver`, standing for its finished `gpuarchiver-*` folders.
        case metalState
        case leftover

        /// In the build folder and listed on their own: removing the build removes them too.
        var goesWithBuild: Bool { self == .shaderCache || self == .obsolete || self == .oldVersion }
    }

    public let url: URL
    /// Space on disk (allocated; a folder counts everything in it); 0 while `measuring`.
    public var size: Int64
    /// A folder still being measured: builds and Xcode builds hold hundreds of thousands of files (a shader cache
    /// alone), so the window lists them first and fills their sizes in.
    public var measuring = false
    public let role: Role
    /// Why it cannot be removed now; nil when it can.
    public let blocked: String?
    public var id: URL { url }

    public var kind: CleanupKind {
        switch role {
        case .original, .converted: .gameFiles
        case .build: .builds
        case .shaderCache: .shaderCaches
        case .obsolete, .oldVersion: .obsolete
        case .ipa: .ipas
        case .xcodeBuild: .xcodeBuilds
        case .installCopies: .installCopies
        case .macApp: .macApps
        case .metalState: .metalState
        case .leftover: .leftovers
        }
    }
}

/// One game's removable files, of every kind.
public struct CleanupGroup: Identifiable, Sendable {
    public let game: Game
    public let files: [CleanupFile]
    public var id: Game.ID { game.id }
    public var size: Int64 { files.reduce(0) { $0 + $1.size } }
}

/// The state of the Free Up Space window: nothing is selected until the user picks it, and deleting needs
/// the confirmation phrase typed.
@MainActor @Observable
public final class Cleanup {
    public enum Phase: Equatable, Sendable {
        case idle, scanning, deleting
        case done(count: Int, size: Int64)
        case failed(String)
    }

    public static let phrase = "yes, I'm sure"

    public private(set) var groups: [CleanupGroup] = []
    /// What belongs to no game: Metal's leftovers, and what no game has in the build folders.
    public private(set) var extras: [CleanupFile] = []
    public var selection: Set<URL> = []
    /// Narrows the games shown, and with them what a kind lists, counts and selects: nothing out of sight is picked.
    /// What was picked before stays picked (hiddenSelection).
    public var search = ""
    public internal(set) var searchRequests = 0
    public var confirmation = ""
    public private(set) var phase: Phase = .idle
    @ObservationIgnored private var scans = 0
    @ObservationIgnored var activity: ActivityLog?
    /// The first scan's entry in the log, until everything is measured; the ones after measure little again.
    @ObservationIgnored var scanID: ActivityLog.Entry.ID?
    @ObservationIgnored private var measuring: Task<Void, Never>?
    /// Sizes kept across launches; none in tests.
    @ObservationIgnored private let cache: SizeCache?
    /// Where the device service keeps its copies; none in tests.
    @ObservationIgnored private let installCopies: URL?
    /// Metal's `com.apple.gpuarchiver` (MetalLeftovers); none in tests.
    @ObservationIgnored private let metalState: URL?
    /// Metal's leftovers too recent to go yet (MetalLeftovers.Waiting).
    private(set) var metalWaiting: MetalLeftovers.Waiting?
    /// macOS doesn't let NX Play see the device service's copies: it needs Full Disk Access.
    public private(set) var installCopiesHidden = false

    /// Folders measured at once: walking is mostly waiting on the disk, and more than a few at a time no longer
    /// helps (an external SSD went from 130 s one at a time to under a minute at 4–6).
    static let parallelMeasures = 4

    public convenience init() { self.init(cache: nil) }

    init(cache: SizeCache?, installCopies: URL? = nil, metalState: URL? = nil) {
        self.cache = cache
        self.installCopies = installCopies
        self.metalState = metalState
    }

    /// Files and sizes again from disk; the selection keeps only what can still be removed. Everything is listed
    /// at once; the builds and Xcode builds are measured after, one at a time, a size already known shown meanwhile.
    public func scan(games: [Game], busy: Set<Game.ID>, buildRoots: [URL] = []) async {
        scans += 1
        let scan = scans
        let previous = phase
        if groups.isEmpty { phase = .scanning }
        if scan == 1 { scanID = activity?.begin(.background, "Measure Games and Builds") }
        let known = Dictionary(
            files.filter { !$0.measuring }.map { ($0.url, $0.size) },
            uniquingKeysWith: { a, _ in a })
        let folder = installCopies
        let metal = metalState
        let (listed, hidden, extra, waiting) = await Task.detached {
            (
                CleanupScanner.groups(games: games, busy: busy, measuring: false, installCopies: folder),
                folder.map { DeviceInstallCopies.apps(in: $0) == nil } ?? false,
                (MetalLeftovers.file(in: metal, gameRunning: !busy.isEmpty).map { [$0] } ?? [])
                    + CleanupScanner.orphans(in: buildRoots, games: games, busy: !busy.isEmpty),
                MetalLeftovers.waiting(in: metal)
            )
        }.value
        guard scan == scans else { return }  // a newer scan started meanwhile
        installCopiesHidden = hidden
        metalWaiting = waiting
        extras = extra.map { file in
            guard let size = known[file.url] else { return file }
            var shown = file
            shown.size = size
            return shown
        }
        apply(
            listed.map { group in
                CleanupGroup(
                    game: group.game,
                    files: group.files.map { file in
                        guard file.measuring, let size = known[file.url] else { return file }
                        var shown = file
                        shown.size = size  // last scan's, until measured again
                        return shown
                    })
            })
        if phase == .scanning { phase = previous == .scanning ? .idle : previous }
        // in the background: a scan returns once everything is listed (Delete rescans before it deletes)
        measuring?.cancel()
        let big = (listed.flatMap(\.files) + extra).filter(\.measuring)
        let cache = cache
        measuring = Task { [weak self] in
            await withTaskGroup(of: CleanupFile.self) { group in
                var pending = big[...]
                func next() {
                    guard let file = pending.popFirst() else { return }
                    group.addTask { CleanupScanner.measure(file, cache: cache) }
                }
                for _ in 0..<Self.parallelMeasures { next() }
                for await measured in group {
                    guard !Task.isCancelled, let self, scan == self.scans else {
                        group.cancelAll()
                        return
                    }
                    self.replace(measured)
                    next()
                }
            }
            guard !Task.isCancelled, let self, scan == self.scans else { return }
            self.logScan()
        }
    }

    private func replace(_ file: CleanupFile) {
        extras = extras.map { $0.url == file.url ? file : $0 }
        groups = groups.map { group in
            CleanupGroup(
                game: group.game, files: group.files.map { $0.url == file.url ? file : $0 })
        }
    }

    /// Whether a big folder is still being measured.
    public var isMeasuring: Bool { files.contains(where: \.measuring) }

    func apply(_ groups: [CleanupGroup]) {
        self.groups = groups
        selection.formIntersection(selectable)
    }

    var files: [CleanupFile] { groups.flatMap(\.files) + extras }
    var selectable: Set<URL> { Set(files.filter { $0.blocked == nil }.map(\.url)) }

    public var selectedFiles: [CleanupFile] { files.filter { selection.contains($0.url) } }
    /// A selected build frees its shader cache and what it no longer uses too, which its own size leaves out.
    public var selectedSize: Int64 {
        let caches = groups.flatMap { group in
            group.files.contains { $0.role == .build && selection.contains($0.url) }
                ? group.files.filter { $0.role.goesWithBuild && !selection.contains($0.url) } : []
        }
        return (selectedFiles + caches).reduce(0) { $0 + $1.size }
    }
    public var totalSize: Int64 { shownFiles.reduce(0) { $0 + $1.size } }

    public func files(_ kind: CleanupKind) -> [CleanupFile] { shownFiles.filter { $0.kind == kind } }
    public func size(_ kind: CleanupKind) -> Int64 { files(kind).reduce(0) { $0 + $1.size } }

    /// "Yes, I'm sure", "yes im sure", "YES I’M SURE": letters and single spaces compared.
    public var isConfirmed: Bool { Self.normalized(confirmation) == Self.normalized(Self.phrase) }

    static func normalized(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0 == " " }.split(separator: " ").joined(
            separator: " ")
    }

    public var canDelete: Bool { !selection.isEmpty && isConfirmed && phase != .deleting }

    /// Deletes the selected files and folders for good (not to the Trash: the point is the space). Scan
    /// first, so a game that became busy meanwhile is skipped.
    public func delete() async {
        let files = selectedFiles.filter { $0.blocked == nil }
        guard canDelete, !files.isEmpty else { return }
        phase = .deleting
        let id = activity?.begin(.you, "Free Up Space", detail: names(of: files))
        let failures = await Task.detached {
            files.reduce(into: [URL: String]()) { failures, file in
                do {
                    if file.role == .build {
                        // only a name and a picture: no reason to keep a build of many GB when they can't be saved
                        try? GameDetails.remember(file.url)
                        for item in CleanupScanner.buildContents(file.url) {
                            try FileManager.default.removeItem(at: item)
                        }
                    } else if file.role == .macApp {
                        try FileManager.default.removeItem(at: file.url)
                        // nxnative's record of what it packed, for the next Make Mac App: no use without the app
                        let key = CleanupScanner.appKey(file.url)
                        if FileManager.default.fileExists(atPath: key.path) {
                            try FileManager.default.removeItem(at: key)
                        }
                    } else if file.role == .metalState {
                        try MetalLeftovers.delete(in: file.url)
                    } else if file.role == .shaderCache {
                        try FileManager.default.removeItem(at: file.url)
                        for suffix in CleanupScanner.shaderCacheSidecars {
                            try? FileManager.default.removeItem(atPath: file.url.path + suffix)
                        }
                    } else {
                        try FileManager.default.removeItem(at: file.url)
                    }
                } catch {
                    failures[file.url] = error.localizedDescription
                }
            }
        }.value
        let removed = files.filter { failures[$0.url] == nil }
        let size = removed.reduce(0) { $0 + $1.size }
        selection = Set(failures.keys)
        confirmation = ""
        if let id { logDeletion(id, count: removed.count, size: size, failures: failures) }
        phase =
            failures.isEmpty
            ? .done(count: removed.count, size: size)
            : .failed(
                "\(removed.count) of \(files.count) removed. Not removed: "
                    + failures.map { "\($0.key.lastPathComponent) (\($0.value))" }.sorted().joined(
                        separator: "; "))
    }
}
