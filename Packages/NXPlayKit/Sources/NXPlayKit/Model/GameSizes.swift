import Foundation

/// Get Info's storage: what a game takes on disk, part by part. The parts Free Up Space can remove are measured as it
/// measures them (CleanupScanner, with its size cache, so a big build isn't walked again while unchanged); then what
/// stays with the saves. Each byte counts once: a build leaves out its saves, cheats, SD card, played shaders and its
/// shader cache, which are parts of their own, and a Mac app counts only what it doesn't share with the build.
public struct GameSizes: Equatable, Sendable {
    public enum Kind: String, Sendable, CaseIterable {
        case gameFiles, build, shaderCache, obsolete, ipa, xcodeBuild, installCopies, macApp
        case saves, cheats, sdCard, playShaders, mods, screenshots

        /// What Free Up Space can remove; the rest is the player's, which it keeps.
        public var isRemovable: Bool {
            switch self {
            case .saves, .cheats, .sdCard, .playShaders, .mods, .screenshots: false
            default: true
            }
        }
    }

    public struct Part: Identifiable, Equatable, Sendable {
        public let kind: Kind
        public let size: Int64
        /// Where it is, for Show in Finder: the folder, or the file when it's one.
        public let url: URL?
        public var id: Kind { kind }
    }

    /// In Kind's order, the empty ones left out.
    public let parts: [Part]
    public var total: Int64 { parts.reduce(0) { $0 + $1.size } }
    /// What Free Up Space could give back, all of it.
    public var removable: Int64 { parts.filter(\.kind.isRemovable).reduce(0) { $0 + $1.size } }

    public init(parts: [Part]) { self.parts = parts }

    /// Walks the game's folders: run it off the main thread. `save`: the game's, when it isn't in the build.
    static func measure(
        _ game: Game, save: URL? = nil, installCopies: URL? = nil, cache: SizeCache? = SizeCache()
    ) -> GameSizes {
        let apps = installCopies.flatMap(DeviceInstallCopies.apps(in:)) ?? []
        let files = CleanupScanner.files(of: game, busy: false, measuring: false, installCopies: apps)
            .map { CleanupScanner.measure($0, cache: cache) }
        var sizes: [Kind: (Int64, URL?)] = [:]
        func add(_ kind: Kind, _ size: Int64, _ url: URL?) {
            guard size > 0 else { return }
            let old = sizes[kind]
            // several of a kind (game files, shader caches): their folder; obsolete/ and old versions share the build's
            let shared = kind == .obsolete ? game.buildFolder : url?.deletingLastPathComponent()
            sizes[kind] = ((old?.0 ?? 0) + size, old == nil ? url : shared)
        }
        for file in files {
            let kind: Kind? =
                switch file.role {
                case .original, .converted: .gameFiles
                case .build: .build
                case .shaderCache: .shaderCache
                case .obsolete, .oldVersion: .obsolete
                case .ipa: .ipa
                case .xcodeBuild: .xcodeBuild
                case .installCopies: .installCopies
                case .macApp: .macApp
                case .metalState, .leftover: nil
                }
            // game files are in the game folder, and the NSPs a build converted in its nsp/
            if let kind { add(kind, file.size, kind == .gameFiles ? game.folder : file.url) }
        }
        if let build = game.buildFolder {
            let run = build.appending(path: "run", directoryHint: .isDirectory)
            // the save, the device save, the other users' and their backups, as removing the build keeps them
            for save in GameScanner.children(of: run) where save.lastPathComponent.hasPrefix("save") {
                add(.saves, CleanupScanner.size(of: save), game.saveFolder ?? run)
            }
            for (kind, name) in [(Kind.cheats, "cheats"), (.sdCard, "sdmc"), (.playShaders, "glslc_play")] {
                let folder = build.appending(path: name, directoryHint: .isDirectory)
                add(kind, CleanupScanner.size(of: folder), folder)
            }
        }
        if let save, !game.contains(save: save) {
            for part in GameScanner.children(of: save.deletingLastPathComponent())
            where part.lastPathComponent.hasPrefix("save") {
                add(.saves, CleanupScanner.size(of: part), save)
            }
        }
        let mods = GameMods.folder(of: game)
        add(.mods, CleanupScanner.size(of: mods), mods)
        if let shots = game.screenshotsFolder { add(.screenshots, CleanupScanner.size(of: shots), shots) }
        return GameSizes(
            parts: Kind.allCases.compactMap { kind in
                sizes[kind].map { Part(kind: kind, size: $0.0, url: $0.1) }
            })
    }
}
