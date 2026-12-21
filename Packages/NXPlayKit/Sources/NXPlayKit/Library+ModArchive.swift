import Foundation

/// Add Mod from Archive… in Game Settings (Model/ModArchive.swift): unpack and check off the main thread, ask before
/// code plugins go in, then move the mods into the Mods folder. Allowed while the game plays or builds, as any mod
/// dropped into the folder: it's used at the next start.
extension Library {
    /// Unpacks an archive into a hidden folder of the game's Mods folder and moves its mods into place, or waits for
    /// a go-ahead for their code plugins and patches (`modArchives`).
    func addMods(
        fromArchive archive: URL, for game: Game, run: @escaping ModArchive.Run = { await ModArchive.tar($0) }
    ) async {
        switch modArchives[game.id] {
        case .adding, .confirming: return
        case .done, nil: break
        }
        let staging = GameMods.folder(of: game).appending(
            path: ModArchive.stagingPrefix + UUID().uuidString, directoryHint: .isDirectory)
        modStagings.insert(staging)
        modArchives[game.id] = .adding
        let name = archive.lastPathComponent, titleID = game.titleID
        do {
            let mods = try await Task.detached {
                try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
                return try await ModArchive.unpack(archive, into: staging, titleID: titleID, run: run)
            }.value
            let unpacked = ModArchive.Unpacked(archive: name, staging: staging, mods: mods)
            if !mods.contains(where: \.hasCode) {
                await install(unpacked, for: game).value
            } else {
                modArchives[game.id] = .confirming(unpacked)
            }
        } catch {
            await removeStaging(staging).value
            activity.record(
                .you, "Add Mod", subject: game.name, detail: error.localizedDescription, state: .failed)
            modArchives[game.id] = .done(
                title: "Couldn\u{2019}t Add the Mod",
                message: "\u{201C}\(name)\u{201D} wasn\u{2019}t added: \(error.localizedDescription)")
        }
    }

    /// The go-ahead for the code, or not; done at once, so the alert closes. Then the unpack folder goes.
    @discardableResult
    func finishAddingMods(for game: Game, install: Bool) -> Task<Void, Never>? {
        guard case .confirming(let unpacked) = modArchives[game.id] else { return nil }
        guard install else {
            modArchives[game.id] = nil
            return removeStaging(unpacked.staging)
        }
        return self.install(unpacked, for: game)
    }

    func dismissModArchiveNotice(for game: Game) {
        if case .done = modArchives[game.id] { modArchives[game.id] = nil }
    }

    /// Unpack folders a run that quit or crashed while unpacking left, at the first load of Game Settings' mods only:
    /// unpacking is itself a change the folder watch reloads for. The ones in use stay, the sheet having been closed
    /// and opened again since; they're listed here, on the main actor, so one made after isn't.
    @discardableResult
    func removeModLeftovers(for game: Game) -> Task<Void, Never> {
        let folder = GameMods.folder(of: game), inUse = Set(modStagings.map(\.lastPathComponent))
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let leftovers = names.filter { $0.hasPrefix(ModArchive.stagingPrefix) && !inUse.contains($0) }
            .map { folder.appending(path: $0, directoryHint: .isDirectory) }
        return Task.detached {
            for leftover in leftovers { ModArchive.remove(leftover) }
        }
    }

    /// Moves the mods into place, and says so for a pack of alternatives; a single mod just shows up in the list.
    private func install(_ unpacked: ModArchive.Unpacked, for game: Game) -> Task<Void, Never> {
        do {
            let names = try moveMods(unpacked, for: game)
            activity.record(
                .you, "Add Mod", subject: game.name, detail: names.joined(separator: ", ") + " from \(unpacked.archive)")
            modArchives[game.id] =
                names.count > 1
                ? .done(
                    title: "Added \(names.count) Mods",
                    message:
                        "Added \(names.count) mods from \u{201C}\(unpacked.archive)\u{201D}. They\u{2019}re off, since they\u{2019}re likely alternatives: turn on the one you want."
                ) : nil
        } catch {
            activity.record(
                .you, "Add Mod", subject: game.name, detail: error.localizedDescription, state: .failed)
            modArchives[game.id] = .done(
                title: "Couldn\u{2019}t Add the Mod",
                message: "\u{201C}\(unpacked.archive)\u{201D} wasn\u{2019}t added: \(error.localizedDescription)")
        }
        return removeStaging(unpacked.staging)
    }

    /// The order file lists the mods before they move, alternatives off, so they never show on: on and last
    /// otherwise, as any new mod. Nothing waits in between, so no change to the order (which saves the mods the list
    /// knows) can drop their lines, and the list knows them before it reloads. The order is the scan's, which drops
    /// the lines of folders gone: an old one of the same name would put a new mod in its place.
    private func moveMods(_ unpacked: ModArchive.Unpacked, for game: Game) throws -> [String] {
        let folder = GameMods.folder(of: game), titleID = game.titleID
        let names = ModArchive.uniqueNames(unpacked.mods.map(\.name), in: folder)
        let before = GameMods.scan(folder, titleID: titleID).map { (name: $0.name, on: $0.isOn) }
        try GameMods.save(order: before + names.map { ($0, !unpacked.isAlternatives) }, in: folder)
        var moved: [String] = []
        defer { gameMods[game.id] = GameMods.scan(folder, titleID: titleID) }
        do {
            for (mod, name) in zip(unpacked.mods, names) {
                try FileManager.default.moveItem(
                    at: mod.folder, to: folder.appending(path: name, directoryHint: .isDirectory))
                moved.append(name)
            }
        } catch {
            // the ones that didn't move leave the order file, as a folder gone would
            try? GameMods.save(order: before + moved.map { ($0, !unpacked.isAlternatives) }, in: folder)
            throw error
        }
        return names
    }

    /// The unpack folder goes off the main thread (a refused archive leaves all it unpacked), then stops being in use.
    private func removeStaging(_ staging: URL) -> Task<Void, Never> {
        Task {
            await Task.detached { ModArchive.remove(staging) }.value
            modStagings.remove(staging)
        }
    }
}
