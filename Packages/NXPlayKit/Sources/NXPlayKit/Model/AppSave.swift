import Foundation

/// Which save Play uses when a game's Mac app keeps one of its own: NX Play's (the build's `run/save`), the app's, or
/// whichever was saved last.
public enum SaveChoice: String, CaseIterable, Sendable {
    case nxplay, app, newer
}

/// A Mac app's own save, in `~/Library/Application Support/nxnative/<title ID>/save`, beside NX Play's. An app opened
/// from Finder before NX Play pointed it at the game's save (nxplay's share_save) keeps playing on from its own, so the
/// two can hold different progress, and Play, which starts the app with NX Play's save, looked like it lost one. The app
/// may be out of NX Play's sight: moved to Applications, or built by nxnative's own GUI into a folder of apps.
public struct AppSave: Sendable {
    /// The app's own save (nxplay's NXPLAY_SAVE=app plays on from it).
    public let folder: URL
    /// The game's title ID, which the game itself has none of before its first build.
    public let titleID: String
    /// The app is in the game's folder or beside its build.
    let hasApp: Bool
    /// NX Play's on one side (`mac`), the app's on the other (`device`).
    public let comparison: SaveComparison

    /// The line nxplay's share_save writes into the app's env.txt when it points the app at NX Play's save.
    static let mark = "# nxplay: the save NX Play plays this game with"

    /// Nil when there's nothing to choose: the app plays on from NX Play's save (or a folder the player set in its
    /// env.txt), or it hasn't saved yet. `save`: NX Play's save, when it isn't in the build (Library+SavePlace.swift).
    public init?(game: Game, save: URL? = nil, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        let apps = home.appending(path: "Library/Application Support/nxnative", directoryHint: .isDirectory)
        guard let id = game.titleID?.uppercased() ?? Self.titleID(ofUnbuilt: game.folder, apps: apps) else { return nil }
        titleID = id
        hasApp = game.macAppURL != nil
        let support = apps.appending(path: id, directoryHint: .isDirectory)
        let env = (try? String(contentsOf: support.appending(path: "env.txt"), encoding: .utf8)) ?? ""
        if env.split(whereSeparator: \.isNewline).contains(where: {
            $0.contains(Self.mark) || $0.hasPrefix("DM_SAVE=")
        }) {
            return nil
        }
        folder = support.appending(path: "save", directoryHint: .isDirectory)
        let app = Self.files(folder)
        guard !app.isEmpty else { return nil }
        comparison = SaveComparison(
            mac: (save ?? game.buildFolder?.appending(path: "run/save", directoryHint: .isDirectory)).map(Self.files) ?? [],
            device: app)
    }

    /// A game with no build beside it: the one whose last Mac app nxnative built from this folder (its
    /// last_build.json, from 2026-12-07 on), else the one its files are named after.
    static func titleID(ofUnbuilt folder: URL, apps: URL) -> String? {
        struct LastBuild: Decodable { let inputPath: String }
        let here = folder.resolvingSymlinksInPath().path
        let built = GameScanner.children(of: apps).filter { app in
            guard let data = try? Data(contentsOf: app.appending(path: "last_build.json")),
                let last = try? JSONDecoder().decode(LastBuild.self, from: data), !last.inputPath.isEmpty
            else { return false }
            let input = URL(filePath: last.inputPath).resolvingSymlinksInPath()
            // the folder, or the one file in it that was given (a NUP)
            return input.path == here || input.deletingLastPathComponent().path == here && !GameScanner.isDirectory(input)
        }.map { $0.lastPathComponent.uppercased() }
        if built.count == 1 { return built[0] }
        // a base game's ID ends in 000, its update's in 800 and its DLC's in 001 on
        let named = GameScanner.children(of: folder)
            .filter { GameScanner.packageExtensions.contains($0.pathExtension.lowercased()) }
            .flatMap { $0.lastPathComponent.matches(of: /\[([0-9A-Fa-f]{13}000)\]/).map { $0.1.uppercased() } }
        return Set(named).count == 1 ? named.first : nil
    }

    /// The save with the device save and the other local users' beside it (SaveSet), one list.
    static func files(_ save: URL) -> [SaveFile] { SaveSet.files(save) }

    public var differs: Bool { !comparison.isIdentical }
    public var nxplaySaved: Date? { comparison.latest(.mac) }
    public var appSaved: Date? { comparison.latest(.device) }
    public var appIsNewer: Bool { comparison.newer == .device }

    /// Whether Play asks. With no app in sight, only for progress NX Play's save lacks: an app deleted long ago leaves
    /// its old save, which shouldn't stop every play.
    public var needsChoice: Bool { differs && (hasApp || appIsNewer) }

    /// Whether Play uses the app's save with this choice.
    public func usesApp(_ choice: SaveChoice) -> Bool {
        switch choice {
        case .nxplay: false
        case .app: true
        case .newer: appIsNewer
        }
    }
}
