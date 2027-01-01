import Foundation

/// One subfolder of the games folder: the NSPs of a game (or its NUP, or a dump of its files) and, once built, its
/// `<title ID>_build` folder.
public struct Game: Identifiable, Hashable, Sendable {
    public enum State: Hashable, Sendable {
        /// Only the packages: nothing extracted yet.
        case notExtracted
        /// The game files are extracted but nxplay has not saved a Mac launcher.
        case extracted
        /// `start_mac.sh` and the Mac host are there: the game starts without a build.
        case ready
    }

    public let folder: URL
    public let name: String
    public let titleID: String?
    public let version: String?
    /// Language codes the game supports (control.nacp); empty before extraction.
    public let languages: [String]
    public let iconURL: URL?
    public let buildFolder: URL?
    /// The IPA build_ipa_from_nsp.py left in the game folder, or beside its build in the build folder (the newest,
    /// when there are several).
    public let ipaURL: URL?
    /// The game files of an IPA built without them (Build IPA › Without the Game Files): nxnative's RomFS image in
    /// the build folder, which goes into the app's folder on the device. Nil when the IPA carries them.
    public var ipaGameFiles: URL? = nil
    /// The IPA and, when it was built without them, its game files: what Finder shows.
    public var ipaFiles: [URL] { [ipaURL, ipaURL == nil ? nil : ipaGameFiles].compactMap(\.self) }
    /// Install on Device's Xcode build (`<id>_build/xcode-derived-data`), kept to make the next install fast.
    /// Stored, not looked up when asked: a card redraws only when its Game changes, so a value read from disk
    /// on the fly kept showing a removed build.
    public let xcodeBuildFolder: URL?
    /// The standalone Mac app Make Mac App packed into the game folder, or beside its build in the build folder
    /// (nxnative's --platform mac-app).
    public var macAppURL: URL? = nil
    /// All the game has in build folders (BuildRoot): every build naming it, their Mac apps with the records beside
    /// them, their IPAs and surveys. What Remove Game and Free Up Space take there, as they take the game folder's.
    public var awayFiles: [URL] = []
    /// The game files are there to build from: NSPs, NSZs, XCIs, XCZs or a NUP, or a dump.
    public let hasPackages: Bool
    /// The build holds the whole game it extracted (`extract/v*` with its code and RomFS image), which nxnative builds
    /// from when the game files are gone (nxplay's extracted_game). Not with a Switch 2 game's DLC images in `aoc/`,
    /// which nxnative takes only with the NUP.
    public var canBuildFromBuild = false
    /// nxnative builds the game from one NUP file, as it can a Switch 2 game (GameNUP).
    public var isNUP = false
    /// nxnative builds the game from a dump of it, as it can a Switch 2 game: no icon or name of its own (GameDump).
    public var isDump = false
    /// What nxnative builds from isn't encrypted (a NUP or a dump): it needs no prod.keys.
    public var isUnencrypted: Bool { isNUP || isDump }
    /// A game file Finder is still copying into the folder: nothing may build from it until it's complete.
    public var isCopying = false
    /// When nxplay last started or ended the game (`run/last_played`); Console Mode puts the latest first.
    public var lastPlayed: Date? = nil
    /// When the folder arrived in the games folder (Finder's Date Added), else when it was made; the library sorts by
    /// it. A Finder copy keeps the source's creation date, so that one alone would date a new copy by its download.
    public var added: Date? = nil
    /// Keep This Build: a `keep` file in the build folder, so nxplay plays the build as it is after an nxnative
    /// update instead of rebuilding it; only Rebuild replaces it.
    public var isKept = false
    /// The Mac app runs older nxnative code than the build, so Play starts the build instead (nxplay's app_is_current):
    /// a rebuild packs it again, or Make Mac App when that couldn't (no game files, a failed pack).
    public var macAppOutdated = false
    /// The game's own nxnative checkout, a `nxnative` link in its folder (Library+NXNative): the library marks the
    /// games that don't build with the shared one, which a link made months ago doesn't say otherwise.
    public var nxnativeLink: NXNativeLink? = nil
    public let state: State

    public var id: String { folder.path }
    /// Switch 2 title IDs start with 04 (Switch 1 ones with 01).
    public var isSwitch2: Bool { titleID?.hasPrefix("04") == true }
    public var isExtracted: Bool { state != .notExtracted }
    public var canExtract: Bool { state == .notExtracted && hasPackages && !isCopying }
    /// Builds read the game files, or without them what the build extracted of them: a rebuild, the IPA and Install
    /// on Device.
    public var canBuildFromFiles: Bool { (hasPackages || canBuildFromBuild) && !isCopying }
    public var canBuildIPA: Bool { canBuildFromFiles }

    /// A game that works can be kept from automatic rebuilds: it needs a build that plays.
    public var canKeep: Bool { state == .ready || isKept }

    public var keepFile: URL? { buildFolder?.appending(path: GameScanner.keepName) }

    public var logsFolder: URL? { existingFolder("logs") }

    /// The Mac host's save (DM_SAVE in the launcher), kept from run to run.
    public var saveFolder: URL? { existingFolder("run/save") }

    /// Whether a save is the build's own, not one in the save folder (Library+SavePlace.swift).
    func contains(save: URL) -> Bool {
        buildFolder.map { save.path == $0.appending(path: "run/save").path } ?? false
    }

    /// nxnative's cheats folder (DM_CHEATS, which nxplay points here): cheat files by build ID and the player's
    /// toggles. Nil until there is a build; it may not exist yet, as only the game window's Cheats panel makes it.
    public var cheatsFolder: URL? {
        buildFolder?.appending(path: "cheats", directoryHint: .isDirectory)
    }

    /// The pictures the game saves to the console's album (nn::album, a game's in-game camera): nxplay points
    /// DM_ALBUM_DIR at ~/Pictures/nxnative/<title ID>, where nxnative's own Mac app puts them, so they are outside
    /// the build that Free Up Space and Remove Game delete. Nil until the game has saved one.
    public var screenshotsFolder: URL? {
        guard let build = buildFolder?.lastPathComponent, build.hasSuffix("_build") else { return nil }
        let folder = Self.albumRoot.appending(path: String(build.dropLast(6)), directoryHint: .isDirectory)
        return FileManager.default.fileExists(atPath: folder.path) ? folder : nil
    }

    static let albumRoot = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Pictures/nxnative", directoryHint: .isDirectory)

    private func existingFolder(_ path: String) -> URL? {
        guard let folder = buildFolder?.appending(path: path, directoryHint: .isDirectory),
            FileManager.default.fileExists(atPath: folder.path)
        else { return nil }
        return folder
    }
}
