import Foundation

/// The builds in the folder for new builds (Library.buildRoot, nxplay's NXPLAY_BUILD_ROOT), by the game folder each
/// names in its `nxplay-game` file: their names say only the title ID, and two copies of a game, or two Macs sharing a
/// games folder, each keep their own. Their Mac apps sit beside them, known by the title ID in their Info.plist, and
/// an IPA is named by its build's `nxplay-ipa`, as its own name says neither.
struct BuildRoot: Sendable {
    static let gameLink = "nxplay-game"
    static let ipaLink = "nxplay-ipa"

    private let builds: [String: [URL]]
    private let apps: [String: [URL]]

    static let none = BuildRoot([])

    init(_ folder: URL?) { self.init(folder.map { [$0] } ?? []) }

    /// The build folder and those set before it (Library.formerBuildRoots).
    init(_ folders: [URL]) {
        var builds: [String: [URL]] = [:]
        var apps: [String: [URL]] = [:]
        for child in folders.flatMap(GameScanner.children(of:)) {
            if GameScanner.isBuildFolder(child) {
                if let game = Self.game(of: child) { builds[Self.key(game), default: []].append(child) }
            } else if GameScanner.isMacApp(child), let id = Self.titleID(ofApp: child) {
                apps[id, default: []].append(child)
            }
        }
        self.builds = builds
        self.apps = apps
    }

    /// The game folder a build names; nil for one nxplay didn't claim.
    static func game(of build: URL) -> URL? {
        guard let text = try? String(contentsOf: build.appending(path: gameLink), encoding: .utf8) else { return nil }
        let path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : URL(filePath: path, directoryHint: .isDirectory)
    }

    /// A folder as both sides see it: nxplay writes the path it was given, the library has its own spelling of it.
    static func key(_ folder: URL) -> String { folder.standardizedFileURL.resolvingSymlinksInPath().path }

    /// Whether no build here names a game.
    var isEmpty: Bool { builds.isEmpty }

    /// The game's builds here.
    func builds(for game: URL) -> [URL] { builds[Self.key(game)] ?? [] }

    /// The Mac apps of these builds' title IDs.
    func apps(of builds: [URL]) -> [URL] {
        builds.flatMap { apps[String($0.lastPathComponent.dropLast("_build".count)).uppercased()] ?? [] }
    }

    /// The IPA a build's nxplay-ipa names, while it's there.
    static func ipa(of build: URL) -> URL? {
        guard let text = try? String(contentsOf: build.appending(path: ipaLink), encoding: .utf8) else { return nil }
        let ipa = URL(filePath: text.trimmingCharacters(in: .whitespacesAndNewlines))
        return FileManager.default.fileExists(atPath: ipa.path) ? ipa : nil
    }

    /// What the game has here besides its builds: their Mac apps with the record nxnative keeps beside each, the IPAs
    /// their nxplay-ipa names, and nxnative's surveys of their title IDs (with --build-root it puts them here too).
    func files(of builds: [URL]) -> [URL] {
        let apps = apps(of: builds).flatMap { [$0, CleanupScanner.appKey($0)] }
        let surveys = builds.map {
            $0.deletingLastPathComponent().appending(
                path: String($0.lastPathComponent.dropLast("_build".count)) + "_survey", directoryHint: .isDirectory)
        }
        return (apps + builds.compactMap(Self.ipa(of:)) + surveys).filter {
            FileManager.default.fileExists(atPath: $0.path)
        }
    }

    static func titleID(ofApp app: URL) -> String? {
        (NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist"))?["DMTitleID"] as? String)?.uppercased()
    }
}
