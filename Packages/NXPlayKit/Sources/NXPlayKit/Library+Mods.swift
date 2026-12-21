import Foundation

/// A game's mods in Game Settings, and the play that loads them (Model/GameMods.swift).
extension Library {
    public func modsFolder(for game: Game) -> URL { GameMods.folder(of: game) }

    /// The mods as they are now, then their files counted off the main thread (a mod can hold thousands).
    public func loadMods(for game: Game) async {
        let folder = GameMods.folder(of: game), titleID = game.titleID
        let mods = await Task.detached { GameMods.scan(folder, titleID: titleID) }.value
        gameMods[game.id] = mods
        await countModFiles(for: game, mods)
    }

    /// Changes in the game's Mods folder, made too, but not NX Play's own order file.
    func modsChanges(for game: Game) -> AsyncStream<Void> {
        FolderWatch.changes(in: GameMods.folder(of: game), root: game.folder, ignoring: [GameMods.orderFile])
    }

    public func setMod(_ name: String, on: Bool, for game: Game) {
        guard var mods = gameMods[game.id], let index = mods.firstIndex(where: { $0.name == name }) else { return }
        activity.record(.you, on ? "Turn On Mod" : "Turn Off Mod", subject: game.name, detail: name)
        mods[index].isOn = on
        saveMods(mods, for: game)
    }

    /// Moves a mod before another, or to the end with nil: the first mod wins a file two of them change.
    public func moveMod(_ name: String, before target: String?, for game: Game) {
        guard var mods = gameMods[game.id], name != target,
            let from = mods.firstIndex(where: { $0.name == name })
        else { return }
        let mod = mods.remove(at: from)
        let to = target.flatMap { target in mods.firstIndex { $0.name == target } } ?? mods.endIndex
        mods.insert(mod, at: to)
        activity.record(.you, "Reorder Mods", subject: game.name, detail: "\(name) to place \(to + 1)")
        saveMods(mods, for: game)
    }

    /// A mod that's on stays while the game is busy: a play reads its files and prepares its code plugins in its
    /// folder, and may build first.
    public func canTrashMod(_ mod: GameMod, for game: Game) -> Bool {
        !(mod.isOn && isBusy(game))
    }

    /// Moves a mod's folder to the Trash, where it can be put back, and leaves it out of the order file, so a folder
    /// of the same name added later starts on and last like any new mod. Nothing changes when it can't go (a volume
    /// without a Trash): NX Play never deletes a mod for good. The error is the caller's to show, as Game Settings is
    /// a sheet and the library's own alert would wait until it closes.
    public func trashMod(
        _ name: String, for game: Game,
        remove: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    ) throws {
        guard var mods = gameMods[game.id], let index = mods.firstIndex(where: { $0.name == name }),
            canTrashMod(mods[index], for: game)
        else { return }
        try remove(mods[index].folder)
        activity.record(.you, "Move Mod to Trash", subject: game.name, detail: name)
        mods.remove(at: index)
        saveMods(mods, for: game)
    }

    private func saveMods(_ mods: [GameMod], for game: Game) {
        gameMods[game.id] = mods
        do {
            try GameMods.save(mods, in: GameMods.folder(of: game))
        } catch {
            problem = "The mods' order couldn't be saved: \(error.localizedDescription)"
        }
        Task { await countModFiles(for: game, mods) }
    }

    private func countModFiles(for game: Game, _ mods: [GameMod]) async {
        let files = await Task.detached { GameMods.files(mods) }.value
        // a later change counts again; only the latest list's counts are kept
        guard gameMods[game.id] == mods else { return }
        modFiles[game.id] = files
    }

    /// DM_EXEFS_PATCHES for every job: the patch folders of the mods that are on, "" for none, so nxplay can tell a
    /// build made with other patches and rebuild it (and the Mac app) at the next play.
    func exefsPatches(for game: Game) -> String {
        let folder = GameMods.folder(of: game)
        guard GameScanner.isDirectory(folder) else { return "" }
        return GameMods.exefsPatches(GameMods.scan(folder, titleID: game.titleID))
    }

    /// NXPLAY_IOS_MODS for an IPA or a device install: the game files of the mods that are on, "" for none.
    func iosMods(for game: Game) -> String {
        let folder = GameMods.folder(of: game)
        guard GameScanner.isDirectory(folder) else { return "" }
        return GameMods.iosRomFS(GameMods.scan(folder, titleID: game.titleID))
    }

    /// DM_ROMFS_OVERLAY for a play of a game with a Mods folder, "" with none on, which also overrides an older
    /// value in its Mac app's env.txt (nxplay's share_save writes it there for a start from Finder); NXPLAY_MODS for
    /// the log: the mods loading, and those that don't although on.
    func modsEnvironment(for game: Game) -> [String: String] {
        let folder = GameMods.folder(of: game)
        guard GameScanner.isDirectory(folder) else { return [:] }
        let mods = GameMods.scan(folder, titleID: game.titleID)
        let overlay = GameMods.overlay(mods)
        var said: [String] = []
        for mod in mods where mod.isOn {
            switch mod.problem {
            case .noRomFS: said.append("\(mod.name) (left out: no romfs folder)")
            case .colonInPath: said.append("\(mod.name) (left out: a colon in its path)")
            case nil:
                if overlay.tooLong.contains(mod) {
                    said.append("\(mod.name) (\(mod.patches.isEmpty ? "" : "its files ")left out: too many mods)")
                } else {
                    said.append(mod.name + (mod.patches.isEmpty ? "" : " (with code patches, built in)"))
                }
            }
        }
        return ["DM_ROMFS_OVERLAY": overlay.value, "NXPLAY_MODS": said.isEmpty ? "none" : said.joined(separator: ", ")]
    }
}
