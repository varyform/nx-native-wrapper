import AppKit
import Foundation
import Observation
import SwiftUI

extension View {
    /// Puts the library in the environment of the app's scenes. Done inside this module: SourceKit-LSP's
    /// indexing build of NXPlayKit leaves out the conformance @Observable generates, so `.environment(library)`
    /// in the app target showed a false "requires that 'Library' conform to 'Observable'" in editors.
    public func library(_ library: Library) -> some View {
        environment(library)
    }
}

/// The app's state: the games folder, its games, and the nxplay jobs. Extractions run one at a time
/// (each is a full build); plays start at once.
@MainActor @Observable
public final class Library {
    enum Keys {
        /// The one games folder before there could be several: read once, into `roots`.
        static let root = "gamesRoot"
        static let roots = "gamesRoots"
        static let nxnative = "nxnativePath"
        static let keys = "keysPath"
        static let metalHUD = "metalHUD"
        static let language = "language"
        static let team = "teamID"
        static let showsLog = "showsLog"
        static let logHeight = "logHeight"
        static let viewStyle = "viewStyle"
        static let gameSort = "gameSort"
        static let gameSortAscending = "gameSortAscending"
        static let fullScreenGames = "fullScreenGames"
        static let saveBackup = "saveBackupRepository"
        static let buildRoot = "buildRoot"
        static let settledBuildRoot = "settledBuildRoot"
        static let formerBuildRoots = "formerBuildRoots"
        static let allowOtherMetal = "allowOtherMetal"
        static let lookUpIssues = "lookUpNXNativeIssues"
        static let contributesPrewarmLists = "contributePrewarmLists"
        static let translatesMissingShaders = "translateMissingShaders"
        static let installUpdatesWhenIdle = "installUpdatesWhenIdle"
        static let cloudSaves = "cloudSaves"
        static let consoleMode = "consoleMode"
        static let controllerPlayers = "controllerPlayers"
        static let controllersInBackground = "controllersInBackground"
        static let globalSettings = "globalSettings"
        static let saveChoices = "appSaveChoices"
        static let saveFolder = "saveFolder"
        static let savePlaces = "savePlaces"
        static let updateBeforePlay = "updateBeforePlay"
        static let remoteEnabled = "remoteEnabled"
        static let remoteToken = "remoteToken"
        static let remotePort = "remotePort"
        static let remoteID = "remoteID"
        static let deviceGames = "deviceGames"
        static let frameRateTrials = "frameRateTrials"
        static let buttonMap = "buttonMap"
        static let versionWarnings = "versionWarnings"
        static let favorites = "favorites"
    }

    /// How a game's players map to the controllers (nxnative's dm/host/front_mac.m): each controller a player of its
    /// own with the keyboard on player 1 (nxnative's default), the keyboard player 1 alone (DM_KBD_PLAYER=own), the
    /// keyboards one more player joining at a key press (separate) or each keyboard a player of its own (each,
    /// nxnative from 2026-12-05 on), or every controller player 1 (DM_PAD_MERGE=1, nxnative's behaviour before local
    /// co-op). nxnative's own Keyboard mode row is hidden for it (LibraryDisk.setByNXPlay).
    public enum ControllerPlayers: String, CaseIterable, Sendable {
        case each, keyboardOwn, keyboardsTogether, keyboardEach, merged
    }

    /// The games as cards with their icons, or as a sortable list.
    public enum ViewStyle: String, CaseIterable, Sendable {
        case grid, list
    }

    /// The games folders (Library+Folders.swift): each a folder of games, or one game's own folder.
    public var roots: [URL] {
        didSet {
            defaults.set(roots.map(\.path), forKey: Keys.roots)
            refresh()
        }
    }
    public var nxnativePath: String {
        didSet {
            defaults.set(nxnativePath, forKey: Keys.nxnative)
            logSetting("nxnative folder", oldValue, nxnativePath)
        }
    }
    public var keysPath: String {
        didSet {
            defaults.set(keysPath, forKey: Keys.keys)
            logSetting("prod.keys", oldValue, keysPath)
        }
    }
    /// A folder of this Mac's own for new builds (nxplay's NXPLAY_BUILD_ROOT, Library+BuildRoot.swift); empty puts them
    /// in the game folder, as before.
    public var buildRootPath: String {
        didSet {
            defaults.set(buildRootPath, forKey: Keys.buildRoot)
            logSetting("Build folder", oldValue, buildRootPath)
        }
    }
    /// The build folder as it was last settled on (Library+BuildRoot's settleBuildRoot): the field changes at each key.
    var settledBuildRootPath: String { didSet { defaults.set(settledBuildRootPath, forKey: Keys.settledBuildRoot) } }
    /// Build folders set before that still hold builds: their games play from them until moved (formerBuildRoots).
    public internal(set) var formerBuildRootPaths: [String] {
        didSet { defaults.set(formerBuildRootPaths, forKey: Keys.formerBuildRoots) }
    }
    /// A clone of the player's private repository that saves are backed up to while games play; empty for none.
    public var saveBackupPath: String {
        didSet {
            defaults.set(saveBackupPath, forKey: Keys.saveBackup)
            logSetting("Save backup", oldValue, saveBackupPath)
        }
    }
    /// Where the saves go of games on a drive that can't keep them (Library+SavePlace.swift); empty for none.
    public var saveFolderPath: String {
        didSet {
            defaults.set(saveFolderPath, forKey: Keys.saveFolder)
            logSetting("Save folder", oldValue, saveFolderPath)
        }
    }
    /// The save folder each game last played from, by title ID; none for a game whose save is in its build.
    var savePlaces: [String: String] {
        didSet { defaults.set(savePlaces, forKey: Keys.savePlaces) }
    }
    /// Whether a folder's drive can keep a save; tests have no exFAT drive.
    @ObservationIgnored var driveClones: (URL) -> Bool = SavePlace.clones
    /// The games whose last save folder was said to be missing: the next Play goes on without it.
    @ObservationIgnored var missingSavesTold: Set<String> = []
    /// Cloud saves (nxnative's DM_SAVE_SYNC): the folder the games' saves sync through, `icloud` for iCloud Drive ›
    /// nxnative Saves, empty for off. Each game keeps its own `<title ID>/save.dmsync` there, which its iPhone app
    /// syncs with too.
    public var cloudSaves: String {
        didSet {
            defaults.set(cloudSaves, forKey: Keys.cloudSaves)
            logSetting("Cloud saves", oldValue, cloudSaves)
        }
    }
    public var controllerPlayers: ControllerPlayers {
        didSet {
            defaults.set(controllerPlayers.rawValue, forKey: Keys.controllerPlayers)
            logSetting("Players", oldValue.rawValue, controllerPlayers.rawValue)
            applyControllerPlayers()
        }
    }

    /// Controllers stay the game's while another app is in front (DM_PAD_BACKGROUND), and the game keeps running
    /// (DM_FOCUS_KEEP): without the second, games that pause out of focus would sit still with their controllers.
    public var controllersInBackground: Bool {
        didSet {
            defaults.set(controllersInBackground, forKey: Keys.controllersInBackground)
            logSetting("Controllers work while another app is in front", oldValue, controllersInBackground)
        }
    }

    private func applyControllerPlayers() {
        gamepad.merged = controllerPlayers == .merged
        gamepad.keyboardOwnPlayer = controllerPlayers == .keyboardOwn
        // Console Mode's A is the game's A: each game may have its own, Console Mode follows the global one
        gamepad.letters = globalChoices[Self.padLetters] == "1"
    }
    /// Settings › Games: the values every game gets unless it has its own, by variable (DM_LANG, DM_FULLSCREEN, …);
    /// a missing one is each game's tested default (Library+GameSettings.swift).
    public internal(set) var globalChoices: [String: String] {
        didSet {
            defaults.set(globalChoices, forKey: Keys.globalSettings)
            applyControllerPlayers()
        }
    }
    /// Each game's settings list (nxplay's nxplay-settings.json), read with the games.
    public internal(set) var settingsLists: [Game.ID: LauncherSettings] = [:]
    /// Each game's mods as Game Settings last read them, and their files once counted (Library+Mods.swift).
    public internal(set) var gameMods: [Game.ID: [GameMod]] = [:]
    public internal(set) var modFiles: [Game.ID: [String: GameModFiles]] = [:]
    /// Add Mod from Archive… by game, and the unpack folders in use, which a sweep of leftovers keeps
    /// (Library+ModArchive.swift).
    var modArchives: [Game.ID: ModArchive.Status] = [:]
    @ObservationIgnored var modStagings: Set<URL> = []
    /// Build shaders with this Mac's Metal compiler when nxnative tested another (its --allow-other-metal):
    /// off by default, as nxnative's; a newer Xcode than nxnative's tested one stops every build otherwise.
    public var allowOtherMetal: Bool {
        didSet {
            defaults.set(allowOtherMetal, forKey: Keys.allowOtherMetal)
            logSetting("Allow another Metal compiler", oldValue, allowOtherMetal)
        }
    }
    /// A shader a game's build lacks is translated when the game first uses it (nxplay's NXPLAY_NVN_RUNTIME,
    /// nxnative's runtime translator): off by default while nxnative tests it.
    public var translatesMissingShaders: Bool {
        didSet {
            defaults.set(translatesMissingShaders, forKey: Keys.translatesMissingShaders)
            logSetting("Translate missing shaders while playing", oldValue, translatesMissingShaders)
        }
    }
    /// A failed build or play looks for nxnative's GitHub issues about the game (NXNativeIssues): on by default, and
    /// only the title ID leaves the Mac.
    public var lookUpIssues: Bool {
        didSet {
            defaults.set(lookUpIssues, forKey: Keys.lookUpIssues)
            logSetting("Look up nxnative's issues", oldValue, lookUpIssues)
        }
    }
    /// nxnative's prewarm contributions: a game's Mac and iPhone apps send the pipelines it prepared (pso_user.tsv),
    /// its title ID and version to nxnative's inbox. On by default, as nxnative's own switch, which is in the Mac
    /// app's settings window that a play skips: NX Play's Settings set it instead (nxplay's NXPLAY_PREWARM_UPLOAD).
    public var contributesPrewarmLists: Bool {
        didSet {
            defaults.set(contributesPrewarmLists, forKey: Keys.contributesPrewarmLists)
            logSetting("Contribute prewarm lists", oldValue, contributesPrewarmLists)
        }
    }
    /// Why each failed job failed (Library+FailureHelp.swift), by job.
    public internal(set) var failures: [Job.ID: FailureReport] = [:]
    /// The games whose next play is Play Current Build whatever Settings say: after a rebuild that failed, the build
    /// nxplay put back.
    @ObservationIgnored var currentBuildOnce: Set<Game.ID> = []
    /// Settings › Updates: a downloaded update installs by itself once nothing runs and nobody is using NX Play
    /// (Library+AutoUpdate.swift). Off by default: NX Play quits and opens again without being asked.
    public var installUpdatesWhenIdle: Bool {
        didSet {
            defaults.set(installUpdatesWhenIdle, forKey: Keys.installUpdatesWhenIdle)
            logSetting("Install updates automatically when idle", oldValue, installUpdatesWhenIdle)
            installUpdateIfIdle()
        }
    }
    @ObservationIgnored var idleUpdateTimer: Timer?
    /// Preferred game language (a DM_LANG code), the global one; empty keeps each game's build language.
    public var language: String { globalChoices["DM_LANG"] ?? "" }
    /// The Apple team that signs device installs; empty picks the first paid one Xcode knows.
    public var teamID: String {
        didSet {
            defaults.set(teamID, forKey: Keys.team)
            logSetting("Apple team", oldValue, teamID)
        }
    }
    /// The log panel under the games; it opens by itself when a job fails.
    public var showsLog: Bool { didSet { defaults.set(showsLog, forKey: Keys.showsLog) } }
    /// The log panel's height in points, as last dragged.
    public var logHeight: Double { didSet { defaults.set(logHeight, forKey: Keys.logHeight) } }
    public var viewStyle: ViewStyle {
        didSet { defaults.set(viewStyle.rawValue, forKey: Keys.viewStyle) }
    }
    /// The grid's and the list's order (Library+Sorting); sortGames(by:) sets both.
    public internal(set) var sort: GameSort {
        didSet { defaults.set(sort.rawValue, forKey: Keys.gameSort) }
    }
    public internal(set) var sortAscending: Bool {
        didSet { defaults.set(sortAscending, forKey: Keys.gameSortAscending) }
    }
    /// The games the grid and the list show; every game again at the next launch, so none seems to have gone.
    public var filter: GameFilter = .all
    /// The one genre the grid and the list show, as the eShop names it (TitleInfo.categories); nil for every genre.
    /// Not kept either.
    public var genre: String?

    public internal(set) var teams: [AppleTeam] = []
    public internal(set) var devices: [Device] = [] {
        didSet { logDevices(before: oldValue) }
    }
    public private(set) var isLoadingDevices = false

    /// Settings › Devices › iPhone & iPad App: the server the iOS app installs games through (Library+Remote.swift).
    public var remoteEnabled: Bool {
        didSet {
            defaults.set(remoteEnabled, forKey: Keys.remoteEnabled)
            logSetting("Let iPhones and iPads install games", oldValue, remoteEnabled)
            applyRemote()
        }
    }
    /// The code the iOS app pairs with; a new one locks out the devices that had the old one.
    public internal(set) var remoteToken: String {
        didSet { defaults.set(remoteToken, forKey: Keys.remoteToken) }
    }
    /// The games each device has had from this Mac, or was seen with, by UDID: title IDs, uppercased. One a device
    /// no longer lists was deleted there (Library+Remote.swift).
    public internal(set) var deviceGames: [String: [String]] {
        didSet { defaults.set(deviceGames, forKey: Keys.deviceGames) }
    }
    /// Why the iOS app's server isn't listening.
    public internal(set) var remoteProblem: String? {
        didSet {
            guard let remoteProblem, remoteProblem != oldValue else { return }
            activity.record(.background, "Serve iPhones and iPads", detail: remoteProblem, state: .failed)
        }
    }
    @ObservationIgnored var remoteServer: RemoteServer?
    /// Optional local override when another app owns the default port (Settings › Devices). Bonjour advertises this
    /// port too, and the pairing QR code carries it. A change restarts the server.
    var remotePort: UInt16 {
        didSet {
            guard remotePort != oldValue else { return }
            defaults.set(remotePort == RemoteServer.defaultPort ? nil : Int(remotePort), forKey: Keys.remotePort)
            logSetting("Port for iPhones and iPads", String(oldValue), String(remotePort))
            restartRemote()
        }
    }
    /// Whether phones on this network can find the server over Bonjour yet (RemoteServer.Advertisement).
    var remoteAdvertisement = RemoteServer.Advertisement.off
    /// The Mac's addresses and Tailscale, for Settings › Devices and the pairing QR code.
    let remoteNetwork: RemoteNetwork
    /// Install NX Play's run, while it goes and after (Library+IOSApp.swift).
    public internal(set) var iosAppInstall: IOSAppInstall?

    public private(set) var games: [Game] = []
    public internal(set) var jobs: [Game.ID: Job] = [:]
    public var selection: Game.ID?
    public var problem: String?
    /// The save transfer sheet, when open.
    public var transfer: SaveTransfer?
    /// The Install & IPA window's game and choices (Library+Pack.swift).
    public var packing: Packing?
    /// A play waiting for the player to choose between NX Play's save and the Mac app's own (Library+AppSave.swift).
    public var saveQuestion: SaveQuestion?
    /// A play waiting for the player to choose between the cloud's save and this Mac's (Library+CloudSave.swift).
    public var cloudSaveQuestion: CloudSaveQuestion?
    /// A play waiting for the player to choose between the saves in two places (Library+SavePlace.swift).
    public var savePlaceQuestion: SavePlaceQuestion?
    /// The games whose play is comparing the cloud's save with this Mac's, or copying the save to its new place.
    @ObservationIgnored var checkingCloudSaves: Set<Game.ID> = []
    /// A play whose nxplay asks whether to update nxnative first (Library+UpdateAsk.swift).
    public var updatePrompt: UpdatePrompt?
    /// What Play does when nxnative has new code for a game built with older code (Settings › General).
    public var updateBeforePlay: UpdateBeforePlay {
        didSet {
            defaults.set(updateBeforePlay.rawValue, forKey: Keys.updateBeforePlay)
            logSetting("When nxnative has new code", oldValue.rawValue, updateBeforePlay.rawValue)
        }
    }
    /// The save choices kept with "Don't ask again", by title ID; Game Settings asks again.
    public internal(set) var saveChoices: [String: SaveChoice] {
        didSet { defaults.set(saveChoices.mapValues(\.rawValue), forKey: Keys.saveChoices) }
    }
    /// The games whose last build packed a version nxnative's profile wasn't brought up on, by game folder
    /// (Library+VersionWarnings.swift): an OLD copy beside the current one shares its title ID.
    /// The games marked Favorite, by game folder (Library+Favorites.swift): an OLD copy beside the current one shares
    /// its title ID.
    public internal(set) var favorites: Set<Game.ID> {
        didSet { defaults.set(favorites.sorted(), forKey: Keys.favorites) }
    }
    public internal(set) var versionWarnings: [Game.ID: VersionWarning] {
        didSet { defaults.set(try? JSONEncoder().encode(versionWarnings), forKey: Keys.versionWarnings) }
    }
    /// Console Mode: the window full screen, the games as a carousel for the couch and a controller.
    public var consoleMode = false {
        // the carousel starts at the game played last
        didSet {
            // NX Play opens in the mode it was left in
            defaults.set(consoleMode, forKey: Keys.consoleMode)
            if consoleMode, !oldValue {
                selection = navigableGames.first?.id
                fetchBanners(retry: true)
                NSCursor.setHiddenUntilMouseMoves(true)
            }
            if !consoleMode {
                showsDetails = false
                showsUpdate = false
            }
        }
    }
    /// Console Mode's update card: the waiting update's notes over the games, opened with Y or the top bar's pill,
    /// never by itself.
    public var showsUpdate = false
    /// Console Mode's details of the selected game (down opens them, up or back closes them): its store page's text,
    /// facts and screenshots under the banner, which slides up.
    public var showsDetails = false {
        didSet {
            if !showsDetails {
                detailsFocus = .text
                shotIndex = 0
                viewingShot = false
            }
        }
    }
    /// What up and down move through in the details: the text (scrolled a page at a time), then the screenshots.
    public enum DetailsFocus: Sendable { case text, screenshots }
    public var detailsFocus = DetailsFocus.text
    /// The screenshot chosen in the details' row, and whether it is shown over the whole screen.
    public var shotIndex = 0
    public var viewingShot = false
    /// An up or down for the details panel to act on: it knows how much of the text is on screen, so it scrolls, moves
    /// to the screenshots, or (up at the top) closes the details. A new serial for each press.
    public struct DetailsScroll: Equatable, Sendable {
        public let down: Bool
        public let serial: Int
    }
    public private(set) var detailsScroll = DetailsScroll(down: false, serial: 0)
    /// The games' eShop banners on disk, by title ID: Console Mode's backdrop (ArtworkStore).
    public private(set) var banners: [String: URL] = [:]
    /// The games' eShop icons on disk, by title ID: Console Mode's tiles, sharper than the game's own icon.
    public private(set) var eshopIcons: [String: URL] = [:]
    /// What the eShop says about the games, by title ID (titledb).
    public private(set) var titleInfo: [String: TitleInfo] = [:]
    /// The games' screenshots on disk, by title ID, fetched when their details open.
    public private(set) var screenshots: [String: [URL]] = [:]
    /// The controller as a remote: moves the selection, plays, toggles Console Mode.
    public let gamepad = Gamepad()
    /// Updates from GitHub releases (a released app only).
    public let updater = AppUpdater()
    /// The Settings tab shown; Check for Updates… opens Updates.
    public var settingsTab = SettingsTab.general
    /// Remote builds between Macs (Settings › Remote): this Mac's paired Macs, and their builds.
    public let macLink: MacLink
    /// This Mac's games another Mac builds now, from a games folder both have (Library+MacClient.swift).
    public internal(set) var sharedJobs: [Game.ID: Job] = [:]
    /// The games folders' ids (SharedFolders), read once.
    @ObservationIgnored var sharedFolderIDs: [URL: String] = [:]

    /// What the player asked for and what NX Play did by itself (Library+Activity.swift, Tools › Activity Log).
    public let activity: ActivityLog
    /// The games were read once: from then on the ones that come and go are logged.
    @ObservationIgnored var hasReadGames = false
    @ObservationIgnored var slowReadLogged = Date.distantPast
    @ObservationIgnored var sleepObservers: [any NSObjectProtocol] = []
    @ObservationIgnored var asleepSince: Date?

    @ObservationIgnored let defaults: UserDefaults
    /// The builds waiting their turn, in the order they start; observed, as the log's Builds list shows that order
    /// and the player can change it (Library+BuildQueue.swift).
    var queue: [Job] = []
    /// Finished builds the player cleared from the Builds list; their logs stay with their games.
    var clearedBuilds: Set<Job.ID> = []
    @ObservationIgnored private var terminationObserver: (any NSObjectProtocol)?
    /// A disk mounted or ejected: the games of a folder on it come or go (Library+Folders.swift).
    @ObservationIgnored var volumeObservers: [any NSObjectProtocol] = []
    /// Bumped when a disk is mounted or ejected: the window starts watching the games folders anew (watchGames).
    public internal(set) var volumeChanges = 0
    @ObservationIgnored private let saveBackup = SaveBackup()
    @ObservationIgnored private var installObservers: [any NSObjectProtocol] = []
    /// bin/install asked NX Play to quit once nothing is running, to replace it (quitWhenIdleNotification).
    public private(set) var quitsWhenIdle = false
    /// File work outside the jobs that quitting would cut short: Free Up Space deleting, a save transfer copying.
    @ObservationIgnored private var tasksInFlight = 0
    @ObservationIgnored let artwork: ArtworkStore
    @ObservationIgnored private var bannerFetch: Task<Void, Never>?
    /// The title IDs artwork was looked for this launch: a refresh doesn't look again for one titledb lacks.
    @ObservationIgnored private var bannersTried: Set<String> = []
    @ObservationIgnored private var screenshotFetches: Set<String> = []
    /// Screenshot mode (Screenshots.swift): sample teams and devices that Xcode and devicectl must not replace.
    @ObservationIgnored let isScreenshot: Bool
    #if DEBUG
        /// The scene screenshot mode shows; RootView opens the Settings window for it.
        var screenshotScene: ScreenshotScene?
    #endif

    /// The library the app starts with: a Debug build launched by bin/screenshots shows sample data instead.
    public static func forLaunch() -> Library {
        #if DEBUG
            if let screenshots = Screenshots.fromArguments() { return screenshots.makeLibrary() }
        #endif
        let library = Library()
        launched = library
        return library
    }

    public convenience init(defaults: UserDefaults = .standard) {
        self.init(defaults: defaults, isScreenshot: false)
    }

    init(defaults: UserDefaults, isScreenshot: Bool, artwork: ArtworkStore = ArtworkStore()) {
        self.defaults = defaults
        self.isScreenshot = isScreenshot
        self.artwork = artwork
        // tests and screenshots leave this Mac's log alone
        activity = ActivityLog(file: isScreenshot ? nil : ActivityLog.standardFile)
        // screenshots and tests pair with nothing: a store of their own, not this Mac's
        macLink = MacLink(
            defaults: defaults,
            store: isScreenshot
                ? MacLinkStore(directory: FileManager.default.temporaryDirectory.appending(path: "nxplay-remote"))
                : .standard,
            isScreenshot: isScreenshot)
        banners = artwork.cachedBanners()
        eshopIcons = artwork.cachedIcons()
        titleInfo = artwork.cachedInfo()
        roots = (defaults.stringArray(forKey: Keys.roots) ?? defaults.string(forKey: Keys.root).map { [$0] } ?? [])
            .map { URL(filePath: $0, directoryHint: .isDirectory) }
        nxnativePath = defaults.string(forKey: Keys.nxnative) ?? AppHome.defaultNXNative
        keysPath = defaults.string(forKey: Keys.keys) ?? NSHomeDirectory() + "/.switch/prod.keys"
        saveBackupPath = defaults.string(forKey: Keys.saveBackup) ?? ""
        saveFolderPath = defaults.string(forKey: Keys.saveFolder) ?? ""
        savePlaces = defaults.dictionary(forKey: Keys.savePlaces) as? [String: String] ?? [:]
        let buildRootPath = defaults.string(forKey: Keys.buildRoot) ?? ""
        self.buildRootPath = buildRootPath
        settledBuildRootPath = defaults.string(forKey: Keys.settledBuildRoot) ?? buildRootPath
        formerBuildRootPaths = defaults.stringArray(forKey: Keys.formerBuildRoots) ?? []
        cloudSaves = defaults.string(forKey: Keys.cloudSaves) ?? ""
        controllerPlayers =
            defaults.string(forKey: Keys.controllerPlayers).flatMap(
                ControllerPlayers.init(rawValue:))
            ?? .each
        controllersInBackground = defaults.bool(forKey: Keys.controllersInBackground)
        globalChoices = Self.loadGlobalChoices(defaults)
        updateBeforePlay =
            defaults.string(forKey: Keys.updateBeforePlay).flatMap(UpdateBeforePlay.init(rawValue:))
            ?? .ask
        saveChoices =
            (defaults.dictionary(forKey: Keys.saveChoices) as? [String: String] ?? [:])
            .compactMapValues(SaveChoice.init(rawValue:))
        allowOtherMetal = defaults.bool(forKey: Keys.allowOtherMetal)
        lookUpIssues = defaults.object(forKey: Keys.lookUpIssues) as? Bool ?? true
        contributesPrewarmLists = defaults.object(forKey: Keys.contributesPrewarmLists) as? Bool ?? true
        translatesMissingShaders = defaults.bool(forKey: Keys.translatesMissingShaders)
        installUpdatesWhenIdle = defaults.bool(forKey: Keys.installUpdatesWhenIdle)
        remoteEnabled = defaults.bool(forKey: Keys.remoteEnabled)
        remotePort = Self.remotePort(defaults.integer(forKey: Keys.remotePort))
        remoteNetwork = RemoteNetwork(sample: isScreenshot)
        let token = defaults.string(forKey: Keys.remoteToken) ?? Self.newRemoteToken()
        defaults.set(token, forKey: Keys.remoteToken)  // a new one is kept: didSet doesn't run in init
        remoteToken = token
        deviceGames = defaults.dictionary(forKey: Keys.deviceGames) as? [String: [String]] ?? [:]
        favorites = Set(defaults.stringArray(forKey: Keys.favorites) ?? [])
        versionWarnings =
            defaults.data(forKey: Keys.versionWarnings).flatMap {
                try? JSONDecoder().decode([Game.ID: VersionWarning].self, from: $0)
            } ?? [:]

        teamID = defaults.string(forKey: Keys.team) ?? ""
        // hidden for a new player (the status bar shows builds; a failure opens it); someone who chose a games folder
        // before this default changed keeps the log they had
        showsLog =
            defaults.object(forKey: Keys.showsLog) as? Bool
            ?? (defaults.string(forKey: Keys.root) != nil)
        logHeight = defaults.object(forKey: Keys.logHeight) as? Double ?? 240
        viewStyle =
            defaults.string(forKey: Keys.viewStyle).flatMap(ViewStyle.init(rawValue:)) ?? .grid
        let sort = defaults.string(forKey: Keys.gameSort).flatMap(GameSort.init(rawValue:)) ?? .name
        self.sort = sort
        sortAscending = defaults.object(forKey: Keys.gameSortAscending) as? Bool ?? sort.startsAscending
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stopAll()
                self?.updater.installOnQuit()
                self?.activity.quit()
            }
        }
        gamepad.onCommand = { [weak self] in self?.handle($0) }
        updater.activity = activity
        if !isScreenshot {
            logLaunch()
            observeSleep()
            observeInstall()
            observeVolumes()
            if let preview = AppUpdater.requestedPreview {
                updater.preview(preview)
            } else {
                updater.start()
            }
        }
        refresh()
        refreshDevices()
        applyControllerPlayers()  // didSet doesn't run for the value read in init
        applyRemote()
        macLink.library = self
        if !isScreenshot {
            macLink.start()
            watchForIdleUpdate()
        }
        // left in Console Mode: open in it, at the game played last (set here, after the games are read)
        if defaults.bool(forKey: Keys.consoleMode), !roots.isEmpty {
            consoleMode = true
        }
    }

    // MARK: - Devices

    public var team: AppleTeam? {
        teams.first { $0.id == teamID } ?? teams.first { !$0.isFree } ?? teams.first
    }

    /// Xcode's teams and the reachable devices; on launch, on activation and after an install.
    public func refreshDevices() {
        guard !isScreenshot else { return }
        teams = AppleTeam.fromXcode()
        guard !isLoadingDevices else { return }
        isLoadingDevices = true
        Task {
            devices = await Device.load()
            isLoadingDevices = false
        }
    }

    // MARK: - Games

    /// nxnative or the Python environment the builds run with is missing: the app asks to run Setup.
    public private(set) var needsSetup = false

    /// What bin/setup needs to know, run from the app: our folder, the bundled project files, the paths in Settings,
    /// and a password prompt for the installers that need an administrator. A developer build keeps the checkout's
    /// layout (no NXPLAY_HOME: bin/setup as a developer runs it, without building the app).
    func setupEnvironment() -> [String: String] {
        var env = NXPlayCommand.environment(
            nxnative: (nxnativePath as NSString).expandingTildeInPath,
            keys: (keysPath as NSString).expandingTildeInPath, venv: AppHome.venv.path)
        // the bundled setup reads the files bundled beside it, for a checkout build too
        if let project = AppHome.setupProject { env["NXPLAY_PROJECT"] = project.path }
        if AppHome.sourceRoot == nil { env["NXPLAY_HOME"] = AppHome.folder.path }
        if let askpass = AppHome.setupProject?.appending(path: "askpass") {
            env["SUDO_ASKPASS"] = askpass.path
        }
        return env
    }

    /// Reads the games from the disk now; coming back to the app does it in the background (refreshInBackground).
    public func refresh() {
        let start = Date.now, before = games
        diskGeneration += 1
        pruneFormerBuildRoots()
        apply(LibraryDisk.read(roots: roots, repo: repoURL, buildRoots: scannedBuildRoots))
        logRead(since: start, before: before)
    }

    var repoURL: URL {
        URL(filePath: (nxnativePath as NSString).expandingTildeInPath, directoryHint: .isDirectory)
    }

    /// What a read found. Only what changed is set: an unchanged list would still redraw every card.
    func apply(_ disk: LibraryDisk) {
        let fm = FileManager.default
        let setup =
            !isScreenshot
            && (!fm.fileExists(atPath: repoURL.path + "/scripts/build_ipa_from_nsp.py")
                || !fm.isExecutableFile(atPath: AppHome.venv.appending(path: "bin/python3").path)
                || !AppHome.venvIsCurrent)
        if needsSetup != setup { needsSetup = setup }
        if games != disk.games {
            IconCache.forgetVersions()
            games = disk.games
        }
        // before the lists: a game nxnative has a profile for gets no frame rate of NX Play's (Library+FrameRateTrial)
        if gameProfiles != disk.profiles { gameProfiles = disk.profiles }
        let lists = withFrameRateTrials(disk.lists)
        if settingsLists != lists { settingsLists = lists }
        writeMissingSettingsLists()
        refreshNews(repo: repoURL, own: disk.ownRepos)
        fetchBanners()
        watchCopies()
    }

    /// The game Game › Get Info shows (Library+GameInfo.swift).
    public var infoGame: Game?

    /// The game Game › Remove Game… asks about (Library+Removal.swift).
    public var removingGame: Game?

    /// The game whose Game Settings are open (Library+GameSettings.swift).
    public var settingsGame: Game?
    /// Bumped by every change to a game's saved choices: they live in nxnative's preferences domains, which
    /// Observation can't see, so the settings views read this to redraw.
    public internal(set) var choicesRevision = 0
    /// Tools › Update All Builds… is open.
    public var showsUpdateAll = false
    /// The queued builds wait while the Mac is on battery (Update All Builds' "only while plugged in"), until the queue
    /// is empty.
    public internal(set) var buildsWaitForPower = false
    /// The next build is waiting for the power adapter.
    public internal(set) var waitingForPower = false
    @ObservationIgnored var isOnBattery: () -> Bool = PowerSource.isOnBattery
    @ObservationIgnored var powerTimer: Timer?
    @ObservationIgnored var powerWait: ActivityLog.Entry.ID?
    @ObservationIgnored var buildActivity: (any NSObjectProtocol)?
    /// A game's choices store, by its domain (org.nxnative.<title ID>); tests give their own.
    @ObservationIgnored var choicesStore: (String) -> UserDefaults? = {
        UserDefaults(suiteName: $0)
    }
    /// The games whose missing settings list was asked of nxplay this launch: once each.
    @ObservationIgnored var settingsListsTried: Set<Game.ID> = []

    /// What nxnative says about the games here that it has a profile for, by game: two folders of one game can build
    /// with different checkouts.
    public private(set) var gameProfiles: [Game.ID: GameProfile] = [:]

    public func profile(_ game: Game) -> GameProfile? { gameProfiles[game.id] }

    /// nxnative's commits to a game's profile since its build, by game: what its next rebuild brings. Two folders of one
    /// game have builds of their own ages.
    public private(set) var profileNews: [Game.ID: [ProfileCommit]] = [:]

    public func news(_ game: Game) -> [ProfileCommit] { profileNews[game.id] ?? [] }

    @ObservationIgnored private var newsTask: Task<Void, Never>?
    @ObservationIgnored private var lastFetch: Date?
    @ObservationIgnored private var newsBuilds: [Game.ID: ProfileNews.Build]?
    @ObservationIgnored private var newsOwnRepos: [Game.ID: URL]?

    /// Looks for profile news when the builds or the games' checkouts changed, and fetches nxnative at most hourly,
    /// never while a job runs (nxplay fetches then too). A refresh comes often (each activation, every few seconds
    /// while a copy runs): one that changes nothing runs no git.
    private func refreshNews(repo: URL, own: [Game.ID: URL]) {
        guard !isScreenshot, newsTask == nil else { return }
        let builds = Dictionary(
            games.compactMap { game -> (Game.ID, ProfileNews.Build)? in
                guard let id = game.titleID?.uppercased(), gameProfiles[game.id] != nil,
                    let tree = game.buildFolder.flatMap(ProfileNews.builtTree)
                else { return nil }
                return (game.id, ProfileNews.Build(titleID: id, tree: tree))
            }, uniquingKeysWith: { a, _ in a })
        let fetch = isIdle && (lastFetch.map { -$0.timeIntervalSinceNow > 3600 } ?? true)
        guard fetch || builds != newsBuilds || own != newsOwnRepos else { return }
        if fetch { lastFetch = .now }
        newsBuilds = builds
        newsOwnRepos = own
        let fetching = fetch ? activity.begin(.background, "Check nxnative for New Code") : nil
        newsTask = Task {
            let news = await Task.detached {
                if fetch {
                    for checkout in Set(own.values).union([repo]) { ProfileNews.fetch(repo: checkout) }
                }
                return ProfileNews.read(repo: repo, builds: builds, own: own)
            }.value
            profileNews = news
            newsTask = nil
            if let fetching {
                let changed = news.values.filter { !$0.isEmpty }.count
                activity.end(
                    fetching,
                    detail: changed == 0
                        ? "nothing new for the games here" : "changes for \(Self.count(changed, "game"))")
            }
        }
    }

    /// Title IDs nxnative has a game profile for (dm/games/<title ID>/game.tsv). A game without one is surveyed and
    /// packed from a provisional profile guessed from its files, which may not boot.
    nonisolated static func profiles(repo: String) -> Set<String> {
        let folder = URL(filePath: repo, directoryHint: .isDirectory).appending(path: "dm/games")
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
        return Set(
            names.filter { fm.fileExists(atPath: folder.appending(path: "\($0)/game.tsv").path) }
                .map { $0.uppercased() })
    }

    /// Counts the reads of the disk, so a background read that a later one overtook leaves its result unused.
    @ObservationIgnored var diskGeneration = 0

    @ObservationIgnored private var copyWatch: Task<Void, Never>?

    /// While Finder is copying a game file in, look again every few seconds, so the game turns extractable by
    /// itself when the copy completes.
    private func watchCopies() {
        guard games.contains(where: \.isCopying), copyWatch == nil else { return }
        copyWatch = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self, !Task.isCancelled else { return }
            copyWatch = nil
            refreshInBackground()
        }
    }

    /// Where saves go, when Settings names a folder.
    var saveBackupRepository: URL? {
        saveBackupPath.isEmpty
            ? nil
            : URL(
                filePath: (saveBackupPath as NSString).expandingTildeInPath,
                directoryHint: .isDirectory)
    }

    public func banner(for game: Game) -> URL? {
        game.titleID.flatMap { banners[$0.uppercased()] }
    }

    public func eshopIcon(for game: Game) -> URL? {
        game.titleID.flatMap { eshopIcons[$0.uppercased()] }
    }

    /// A game's artwork wherever it shows: the eShop icon once it is on disk (sharper), else the game's own.
    public func icon(for game: Game) -> URL? { eshopIcon(for: game) ?? game.iconURL }

    public func info(for game: Game) -> TitleInfo? {
        game.titleID.flatMap { titleInfo[$0.uppercased()] }
    }

    public func screenshots(for game: Game) -> [URL] {
        game.titleID.flatMap { screenshots[$0.uppercased()] } ?? []
    }

    /// Downloads the eShop artwork and details of the games Console Mode shows that lack any, ahead of it: at each
    /// refresh (launch, a new game), in Console Mode's order, so the game it opens on comes first, each shown as it
    /// lands. A title looked for once this launch is left alone until Console Mode opens (`retry`), which tries the
    /// missing ones again. Screenshots use what is on disk.
    func fetchBanners(retry: Bool = false) {
        guard !isScreenshot, bannerFetch == nil else { return }
        let wanted = Self.consoleOrder(games).compactMap { $0.titleID?.uppercased() }.filter {
            (banners[$0] == nil || eshopIcons[$0] == nil || titleInfo[$0] == nil)
                && (retry || !bannersTried.contains($0))
        }
        guard !wanted.isEmpty else { return }
        bannersTried.formUnion(wanted)
        let fetching = activity.begin(
            .background, "Download Artwork and Details", detail: "for \(Self.count(wanted.count, "game"))")
        bannerFetch = Task { [weak self, artwork] in
            await artwork.fetch(wanted) { id, found in
                await MainActor.run {
                    guard let self else { return }
                    if let banner = found.banner { self.banners[id] = banner }
                    if let icon = found.icon {
                        IconCache.forgetVersions()
                        self.eshopIcons[id] = icon
                    }
                    if let info = found.info { self.titleInfo[id] = info }
                }
            }
            guard let self else { return }
            bannerFetch = nil
            let found = wanted.count { self.banners[$0] != nil || self.eshopIcons[$0] != nil || self.titleInfo[$0] != nil }
            activity.end(fetching, detail: found == wanted.count ? "" : found == 0 ? "none found" : "found for \(found)")
        }
    }

    /// A game's screenshots, downloaded the first time its details open.
    func loadScreenshots(_ game: Game) {
        guard let id = game.titleID?.uppercased(), screenshots[id] == nil,
            screenshotFetches.insert(id).inserted
        else { return }
        // the ones on disk are only read
        let onDisk = FileManager.default.fileExists(atPath: artwork.directory.appending(path: "screenshots/\(id)").path)
        let start = Date.now
        Task { [weak self, artwork] in
            let files = await artwork.screenshots(for: id)
            if !onDisk, !files.isEmpty {
                self?.activity.record(
                    .background, "Download Screenshots", subject: game.name, detail: "\(files.count)", since: start)
            }
            // none yet (the details not fetched): asked again next time
            if !files.isEmpty { self?.screenshots[id] = files }
            self?.screenshotFetches.remove(id)
        }
    }

    public var selectedGame: Game? {
        games.first { $0.id == selection } ?? selection.flatMap { jobs[$0]?.game }
    }

    public var extractableGames: [Game] {
        games.filter { $0.canExtract && !isBusy($0) }
    }

    /// The game's job here, or another Mac's build of it while that runs (Library+MacClient.swift).
    public func job(for game: Game) -> Job? {
        if let shared = sharedJobs[game.id], shared.status.isActive || jobs[game.id] == nil { return shared }
        return jobs[game.id]
    }

    /// The builds to show progress for (Job.showsProgress): the running ones first, then the waiting ones in their turn.
    public var buildingJobs: [Job] {
        // the waiting ones in the order they start, then another Mac's waiting ones by game
        let turn = Dictionary(queue.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        return (Array(jobs.values) + sharedJobs.values).filter(\.showsProgress).sorted {
            ($0.status == .running ? 0 : 1, turn[$0.id] ?? Int.max, $0.game.name) < (
                $1.status == .running ? 0 : 1, turn[$1.id] ?? Int.max, $1.game.name
            )
        }
    }

    /// 0…1 across the builds (their average), nil when none runs: the Dock's and the status bar's.
    public var buildFraction: Double? {
        // a play getting ready has no amount yet: the Dock shows nothing rather than a bar at 0 for a few seconds
        let building = buildingJobs.filter { !$0.isPreparing }
        guard !building.isEmpty else { return nil }
        return building.reduce(0) { $0 + $1.progressFraction } / Double(building.count)
    }

    public func isBusy(_ game: Game) -> Bool {
        jobs[game.id]?.status.isActive == true || isBuildingElsewhere(game)
    }

    // MARK: - Jobs

    public func extract(_ game: Game) { run(.extract, game) }
    public func rebuild(_ game: Game) { run(.rebuild, game) }
    public func makeMacApp(_ game: Game) { run(.macApp, game) }
    public func install(_ game: Game, on device: Device) { run(.install(device), game) }

    /// Keep This Build on or off: nxplay reads the keep file before it rebuilds after an nxnative update.
    public func setKept(_ kept: Bool, _ game: Game) {
        guard let file = game.keepFile else { return }
        do {
            if kept {
                try Data(
                    "Kept by NX Play: nxnative updates don't rebuild this build; Rebuild does.\n"
                        .utf8
                )
                .write(to: file)
            } else if FileManager.default.fileExists(atPath: file.path) {
                try FileManager.default.removeItem(at: file)
            }
        } catch {
            problem = "Could not change Keep This Build: \(error.localizedDescription)"
        }
        activity.record(.you, kept ? "Keep Build" : "Stop Keeping Build", subject: game.name)
        refresh()
    }

    /// Opens the save transfer for a game; the copy NX Play installs is preferred when a device has several.
    public func transferSaves(_ game: Game) {
        refreshDevices()
        var bundleID: String?
        if let team, let titleID = game.titleID {
            bundleID = Self.bundleID(titleID: titleID, team: team)
        }
        let transfer = SaveTransfer(game: game, save: save(of: game), preferredBundleID: bundleID)
        transfer.activity = activity
        self.transfer = transfer
    }

    // MARK: - Search

    /// The library's search field (grid and list); Console Mode shows every game.
    public var search = ""
    /// Edit › Find Games… asks the window to focus the search field: each request counts up.
    public private(set) var searchRequests = 0

    public func findGames() { searchRequests += 1 }
    /// The search field let go (Esc, Return): the grid takes the keys back, or nothing would and they'd beep.
    private(set) var gridFocusRequests = 0

    func focusGrid() { gridFocusRequests += 1 }

    // MARK: - Navigation (controller, Console Mode keys)

    /// The games in the order the grid shows them: the favorites, the extracted ones, then the rest. Console Mode
    /// only has the extracted ones, the games it can play, the last played first and the never played after them by
    /// name.
    public var navigableGames: [Game] {
        guard consoleMode else {
            let sections = sections(of: shownGames)
            return sections.favorites + sections.games + sections.notExtracted
        }
        // the window's filter and genre carry over; not its search, which Console Mode has no field to show or clear
        return Self.consoleOrder(
            Self.filtered(
                games, search: "", filter: filter, genre: genre, genres: genres(of:),
                needsAttention: needsAttention))
    }

    /// Console Mode's games: the extracted ones, the last played first, the never played after them by name.
    static func consoleOrder(_ games: [Game]) -> [Game] {
        let extracted = games.filter(\.isExtracted)
        return extracted.filter { $0.lastPlayed != nil }.sorted { $0.lastPlayed! > $1.lastPlayed! }
            + extracted.filter { $0.lastPlayed == nil }
    }

    /// Play, or Extract when it can; nothing while the game is busy or still copying.
    private func confirm() {
        guard let game = selectedGame, !isBusy(game), game.isExtracted || game.canExtract else {
            return
        }
        primaryAction(for: game)
    }

    /// The details open: up and down go to the panel; left and right choose the game, or the screenshot once the
    /// screenshots have the focus; A plays, or shows the chosen screenshot over the whole screen; B closes, the
    /// screenshot first.
    private func handleDetails(_ command: Gamepad.Command) {
        let shots = selectedGame.map(screenshots(for:))?.count ?? 0
        if viewingShot {
            switch command {
            case .left: shotIndex = max(0, shotIndex - 1)
            case .right: shotIndex = min(max(0, shots - 1), shotIndex + 1)
            case .menu, .info: break
            default: viewingShot = false  // up, down, A and B all close it
            }
            return
        }
        switch command {
        case .up, .down:
            detailsScroll = DetailsScroll(down: command == .down, serial: detailsScroll.serial + 1)
        case .left, .right:
            if detailsFocus == .screenshots {
                shotIndex = min(max(0, shotIndex + (command == .left ? -1 : 1)), max(0, shots - 1))
            } else {
                move(command == .left ? -1 : 1)
                shotIndex = 0
                selectedGame.map(loadScreenshots)
            }
        case .confirm:
            if detailsFocus == .screenshots, shots > 0 { viewingShot = true } else { confirm() }
        case .back: showsDetails = false
        case .menu, .info: break
        }
    }

    /// One step through the games; with nothing selected, the first one.
    func move(_ step: Int) {
        let games = navigableGames
        guard !games.isEmpty else { return }
        guard let index = games.firstIndex(where: { $0.id == selection }) else {
            selection = games.first?.id
            return
        }
        selection = games[min(max(index + step, 0), games.count - 1)].id
    }

    func handle(_ command: Gamepad.Command) {
        // the couch has no use for the pointer: hidden while the controller or the keys drive Console Mode, back as
        // soon as the mouse moves
        if consoleMode || command == .menu { NSCursor.setHiddenUntilMouseMoves(true) }
        if saveQuestion != nil {
            handleSaveQuestion(command)
            return
        }
        if savePlaceQuestion != nil {
            handleSavePlaceQuestion(command)
            return
        }
        if cloudSaveQuestion != nil {
            handleCloudSaveQuestion(command)
            return
        }
        if updatePrompt != nil {
            handleUpdatePrompt(command)
            return
        }
        if consoleMode, showsUpdate, command != .menu {
            handleUpdate(command)
            return
        }
        if command == .info {
            openUpdate()
            return
        }
        if consoleMode, showsDetails, command != .menu {
            handleDetails(command)
            return
        }
        switch command {
        // Console Mode's row is horizontal: down opens the selected game's details
        case .down where consoleMode:
            showsDetails = true
            selectedGame.map(loadScreenshots)
        case .up where consoleMode: break
        case .left, .up: move(-1)
        case .right, .down: move(1)
        case .confirm: confirm()
        case .back:
            if transfer != nil {
                transfer = nil
            } else if showsDetails {
                showsDetails = false
            } else if consoleMode {
                consoleMode = false
            }
        case .menu: consoleMode.toggle()
        case .info: break
        }
    }

    public func extractAll() {
        let games = extractableGames
        activity.record(.you, "Extract All", detail: Self.count(games.count, "game"))
        for game in games { run(.extract, game, select: false) }
    }

    public func primaryAction(for game: Game) {
        game.isExtracted ? play(game) : extract(game)
    }

    /// `appSave`: a play with the Mac app's own save (NXPLAY_SAVE=app), the folder its backup follows. `cloudChoice`:
    /// the player's answer when the cloud's save and this Mac's both changed (Library+CloudSave.swift).
    func run(
        _ kind: Job.Kind, _ game: Game, select: Bool = true, appSave: URL? = nil,
        cloudChoice: CloudSave.Choice = .none, intoGameFolder: Bool = false,
        askedBy: String? = nil
    ) {
        guard !isBusy(game) else { return }
        if game.isKept, kind.rewritesTheMacBuild {
            problem = Self.keptBuildProblem
            activity.record(
                askedBy == nil ? .you : .remote, kind.actionTitle, subject: game.name, detail: "the build is kept",
                state: .failed)
            return
        }
        guard var command = command(kind, game) else {
            activity.record(
                askedBy == nil ? .you : .remote, kind.actionTitle, subject: game.name, detail: problem ?? "",
                state: .failed)
            return
        }
        // a build another Mac asked for goes where that Mac finds it: the game folder both have (Library+MacHost)
        if intoGameFolder { command.environment["NXPLAY_BUILD_ROOT"] = nil }
        // spelled out either way, so the shell's environment can't decide
        // the save folder (Library+SavePlace.swift): a play's own, and for a pack or a moved build, which point the Mac
        // app's start from Finder at the save, the one it's in
        command.environment["NXPLAY_SAVE_ROOT"] =
            (kind == .play ? saveRoot(for: game)?.path : playedSaveRoot(of: game)) ?? ""
        if kind == .play {
            command.environment["NXPLAY_SAVE"] = appSave == nil ? "nxplay" : "app"
            // the local user the game opens with (Library+AccountUser.swift), user 1 too
            command.environment["DM_USER"] = String(accountUser(for: game, save: appSave))
            // with cloud saves on, every play says NX Play asks: the host then never picks between two changed saves
            if command.environment["DM_SAVE_SYNC"] != "0" {
                command.environment["DM_SAVE_SYNC_CHOICE"] = cloudChoice.environment
            }
        }
        let job = Job(kind: kind, game: game, command: command)
        if let note = Library.ownRepoNote(in: game.folder) { job.note(note) }
        job.onFinish = { [weak self] job in self?.finished(job) }
        job.onAsk = { [weak self] _ in self?.presentNextAsk() }
        track(job, askedBy: askedBy)
        jobs[game.id] = job
        if select { selection = game.id }
        if kind == .play {
            // macOS asks NX Play, the app that starts the game, for the microphone and Bluetooth: before the game,
            // not in it
            let microphone = Self.wantsMicrophone(command.environment)
            let bluetooth = Self.wantsBluetooth(command.environment)
            if microphone || bluetooth {
                Task { [weak self] in
                    if microphone { await self?.askForMicrophone(job) }
                    if bluetooth { await self?.askForBluetooth(job) }
                    job.start()
                }
            } else {
                job.start()
            }
            if let repo = saveBackupRepository { saveBackup.watch(job, into: repo, save: appSave ?? playedSaveRoot(of: game).flatMap { _ in save(of: game) },
                    activity: activity) }
        } else {
            queue.append(job)
            startNextExtraction()
        }
    }

    func finished(_ job: Job) {
        if updatePrompt?.job === job {
            updatePrompt = nil
            presentNextAsk()
        }
        refresh()
        let made = games.first { $0.id == job.game.id }
        // a first play builds the game, and only then is its title ID known
        if job.kind == .play, job.game.titleID == nil, let id = made?.titleID?.uppercased(),
            let root = job.command.environment["NXPLAY_SAVE_ROOT"] ?? nil, !root.isEmpty
        {
            savePlaces[id] = root
        }
        // what was made, in Finder
        var files: [URL] = []
        if case .pack(let request) = job.kind, request.device == nil { files = made?.ipaFiles ?? [] }
        if job.kind == .macApp, let app = made?.macAppURL { files = [app] }
        if job.status == .succeeded, !files.isEmpty { NSWorkspace.shared.activateFileViewerSelecting(files) }
        if let device = job.installsOn {
            if job.status == .succeeded, let id = job.game.titleID {
                remember([id], on: device.id)
                // the copy the device service kept of this install replaces the ones of older builds
                let start = Date.now, name = job.game.name
                Task {
                    let freed = await Task.detached(priority: .utility) { DeviceInstallCopies.removeOlder(of: id) }.value
                    guard freed > 0 else { return }
                    activity.record(
                        .background, "Remove Older Install Copies", subject: name, detail: Self.size(freed), since: start)
                }
            }
            refreshDevices()
        }
        noteVersionWarning(of: job)
        // a failure's reason is in its output: show it
        explainFailure(job)
        logEnd(of: job)
        if case .failed = job.status {
            showsLog = true
            selection = job.game.id
            // in the background: a badge on the Dock icon until NX Play is opened again
            if !isScreenshot, NSApp?.isActive == false { NSApp.dockTile.badgeLabel = "!" }
        }
        startNextExtraction()
        quitIfIdle()
    }

    /// The next queued build, one at a time; with Update All Builds' "only while plugged in", not on battery
    /// (Library+UpdateAll.swift).
    func startNextExtraction() {
        queue.removeAll { $0.status != .queued }
        defer { holdAwakeWhileBuilding() }
        guard !jobs.values.contains(where: { $0.kind != .play && $0.status == .running }) else {
            return
        }
        // a game another Mac builds into a folder both have waits for it (Library+MacClient.swift)
        guard let next = queue.first(where: { !isBuildingElsewhere($0.game) }) else {
            if queue.isEmpty {
                buildsWaitForPower = false
                setWaitingForPower(false)
            }
            return
        }
        if buildsWaitForPower, isOnBattery() {
            setWaitingForPower(true)
            return
        }
        setWaitingForPower(false)
        queue.removeAll { $0 === next }
        next.start()
    }

    // MARK: - Install (bin/install)

    /// Posted by bin/install: quit as soon as no game, build or file work is running, so the app can be replaced
    /// without cutting anything short. Answered from inside the app, so nothing can start between the check and the quit.
    static let quitWhenIdleNotification = Notification.Name("com.varyform.nxplay.quitWhenIdle")
    /// Posted by bin/install when it is cancelled while waiting.
    static let stayOpenNotification = Notification.Name("com.varyform.nxplay.stayOpen")

    /// Nothing running that quitting would stop: no job (queued or running) and no file work in flight.
    public var isIdle: Bool {
        tasksInFlight == 0 && !jobs.values.contains { $0.status.isActive }
    }

    /// Runs file work that must not be cut short by bin/install's quit.
    public func inFlight(_ work: () async -> Void) async {
        tasksInFlight += 1
        await work()
        tasksInFlight -= 1
        quitIfIdle()
    }

    /// Installs the staged update now: NX Play quits once no game, build or file work runs, and opens again.
    public func restartToUpdate(byItself: Bool = false) {
        guard case .ready(let version, _) = updater.state else { return }
        activity.record(byItself ? .background : .you, "Restart to Update", detail: version)
        updater.relaunchAfterUpdate()
        requestQuitWhenIdle(true)
    }

    func requestQuitWhenIdle(_ on: Bool) {
        quitsWhenIdle = on
        quitIfIdle()
    }

    private func observeInstall() {
        let center = DistributedNotificationCenter.default()
        installObservers = [
            (Self.quitWhenIdleNotification, true), (Self.stayOpenNotification, false),
        ].map { name, on in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.requestQuitWhenIdle(on) }
            }
        }
    }

    @ObservationIgnored var terminate: () -> Void = { NSApp.terminate(nil) }

    func quitIfIdle() {
        guard quitsWhenIdle, isIdle else { return }
        terminate()
    }

    private func stopAll() {
        queue.removeAll()
        jobs.values.forEach { $0.terminate() }
    }

    private func command(_ kind: Job.Kind, _ game: Game) -> NXPlayCommand? {
        let fm = FileManager.default
        // a game pinned to its own checkout (<game>/nxnative) builds with it, on every job kind
        let repo = nxnativeRepo(for: game)
        let keys = (keysPath as NSString).expandingTildeInPath
        guard let script = AppHome.script else {
            problem = "The nxplay script is missing from the app bundle."
            return nil
        }
        guard fm.fileExists(atPath: repo + "/scripts/build_ipa_from_nsp.py") else {
            problem =
                "No nxnative checkout at \(repo). Open Setup to install it, or set its folder in Settings."
            return nil
        }
        // playing a ready game only needs the keys when nxnative changed and it rebuilds; nxplay says so then. A NUP's or
        // a dump's files aren't encrypted: they never need them
        guard (kind == .play && game.state == .ready) || game.isUnencrypted || fm.fileExists(atPath: keys) else {
            problem = "No prod.keys at \(keys). Set the file in Settings."
            return nil
        }
        // the game's settings (its own, else the global ones): each a variable the game reads; the language goes
        // through nxplay's --lang, which swaps it into the launcher's command
        var choices = kind == .play ? playEnvironment(for: game) : [:]
        let lang =
            (choices.removeValue(forKey: "DM_LANG") ?? GameLanguage.choose(language, for: game))
            .map { ["--lang", $0] } ?? []
        var environment = NXPlayCommand.environment(
            nxnative: repo, keys: keys, venv: AppHome.venv.path)
        // turned off, an iPhone app is built without the inbox's address, so it never sends; a Mac app's play sets
        // the app's own switch (and an update's repack keeps the address, for when it's turned on again)
        environment["NXPLAY_PREWARM_UPLOAD"] = contributesPrewarmLists ? "1" : "0"
        environment["NXPLAY_BUILD_ROOT"] = buildRootSet?.path
        environment["NXPLAY_FORMER_BUILD_ROOTS"] = formerBuildRootsEnvironment
        // the mods' code patches go into every build: the Mac build, its app, an IPA and a device install
        environment["DM_EXEFS_PATCHES"] = exefsPatches(for: game)
        // and their game files into an iPhone app, which layers them over the game's
        switch kind {
        case .pack, .install: environment["NXPLAY_IOS_MODS"] = iosMods(for: game)
        default: break
        }
        if !contributesPrewarmLists {
            switch kind {
            case .pack, .install: environment["DM_PREWARM_UPLOAD_URL"] = ""
            default: break
            }
        }
        var arguments: [String]
        switch kind {
        case .extract: arguments = ["--build-only", game.folder.path]
        case .rebuild: arguments = ["--rebuild", "--build-only", game.folder.path]
        case .pack(let request):
            guard let packed = packArguments(request, game: game, lang: lang, environment: &environment) else {
                return nil
            }
            arguments = packed
        case .macApp: arguments = ["--mac-app"] + lang + [game.folder.path]
        case .moveBuild: arguments = ["--move-build", game.folder.path]
        case .play:
            // Console Mode starts every game in full screen, whatever its setting (--fullscreen wins over the
            // environment)
            arguments = (consoleMode ? ["--fullscreen"] : []) + lang + [game.folder.path]
            choices.forEach { environment[$0.key] = $0.value }
            // the game's own button map over the global one: kept in its store, not a row of its list
            let map = buttonMap(for: game)
            environment[Self.padMap] = map.isDefault ? nil : map.spec
            let said = choices.keys.sorted() + (map.isDefault ? [] : [Self.padMap])
            if !said.isEmpty {
                environment["NXPLAY_SETTINGS"] = said.joined(separator: " ")
            }
            // the host reads it from the environment start_mac.sh inherits; off means off, not the shell's
            environment["DM_SAVE_SYNC"] = Self.cloudSaveTarget(cloudSaves)
            environment["NXPLAY_UPDATE"] =
                currentBuildOnce.remove(game.id) != nil
                ? UpdateBeforePlay.current.rawValue : updateBeforePlay.rawValue
            environment["NXPLAY_NVN_RUNTIME"] = translatesMissingShaders ? "1" : "0"
            modsEnvironment(for: game).forEach { environment[$0.key] = $0.value }
            Self.controllerEnvironment(controllerPlayers, inBackground: controllersInBackground).forEach { environment[$0.key] = $0.value }
        case .install(let device):
            let request = PackRequest(target: .device(device), signing: .xcodeTeam)
            guard let packed = packArguments(request, game: game, lang: lang, environment: &environment) else {
                return nil
            }
            arguments = packed
        }
        // an nxplay option, before the game folder (a play can rebuild too)
        if allowOtherMetal { arguments.insert("--allow-other-metal", at: 0) }
        return NXPlayCommand(script: script, arguments: arguments, environment: environment)
    }

    /// nxnative's switches for the controller settings, each said either way so the shell's environment can't decide.
    static func controllerEnvironment(_ players: ControllerPlayers, inBackground: Bool = false) -> [String: String?] {
        let keyboard: String? =
            switch players {
            case .keyboardOwn: "own"
            case .keyboardsTogether: "separate"
            case .keyboardEach: "each"
            case .each, .merged: nil
            }
        return [
            "DM_PAD_MERGE": players == .merged ? "1" : "0",
            "DM_KBD_PLAYER": keyboard,
            "DM_PAD_BACKGROUND": inBackground ? "1" : "0",
            "DM_FOCUS_KEEP": inBackground ? "1" : "0",
        ]
    }

    /// DM_SAVE_SYNC for a play: `icloud`, a folder with ~ expanded, or `0` for off.
    static func cloudSaveTarget(_ setting: String) -> String {
        let value = setting.trimmingCharacters(in: .whitespaces)
        if value.isEmpty { return "0" }
        return value == "icloud" ? value : (value as NSString).expandingTildeInPath
    }

    static let keptBuildProblem = """
        This game's build is kept. Building an IPA, a Mac app or installing on a device rewrites files the kept \
        build runs, so turn off Keep This Build first.
        """

    /// App IDs are unique across all teams, so nxnative's default org.nxnative.<title ID> may already
    /// belong to someone else: put the team in it. Stable, so a reinstall updates the same app and keeps its saves.
    nonisolated static func bundleID(titleID: String, team: AppleTeam) -> String {
        "org.nxnative.\(team.id.lowercased()).\(titleID.lowercased())"
    }

}
