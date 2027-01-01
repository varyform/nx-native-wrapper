import Foundation

/// A play asking which save to go on from: the game's saves now go to another place (Settings › Saves › Save folder),
/// and both places have one. The other stays: in its old place, or in the new one's backups.
public struct SavePlaceQuestion: Identifiable, Sendable {
    public enum Row: CaseIterable, Sendable {
        case old, new, cancel
    }

    public let game: Game
    let old: URL
    let new: URL
    /// The save folder's path the game's saves go to, nil for its build.
    let root: String?
    public let oldSaved: Date?
    public let newSaved: Date?
    public var focus: Row
    public var id: Game.ID { game.id }

    public var oldIsNewer: Bool { (oldSaved ?? .distantPast) > (newSaved ?? .distantPast) }

    init(game: Game, old: URL, new: URL, root: String?, comparison: SaveComparison) {
        self.game = game
        self.old = old
        self.new = new
        self.root = root
        oldSaved = comparison.latest(.mac)
        newSaved = comparison.latest(.device)
        focus = .new
        if oldIsNewer { focus = .old }
    }
}

/// Where each game's save is (issue #47): in its build, unless a play has moved it to the save folder. Only a play
/// moves one; everything else that shows, copies or backs up a save asks `save(of:)`.
extension Library {
    var saveFolderRoot: URL? {
        saveFolderPath.isEmpty
            ? nil : URL(filePath: (saveFolderPath as NSString).expandingTildeInPath, directoryHint: .isDirectory)
    }

    /// The save folder the game last played from, nil for its build.
    func playedSaveRoot(of game: Game) -> String? { game.titleID.flatMap { savePlaces[$0.uppercased()] } }

    /// The save folder its next play uses, nil for its build: when the build's drive can't keep a save, and for a game
    /// that already plays from one, so moving its build to another drive doesn't leave its progress behind.
    func saveRoot(for game: Game) -> URL? {
        guard let root = saveFolderRoot else { return nil }
        if playedSaveRoot(of: game) != nil { return root }
        return driveClones(game.buildFolder ?? buildRootSet ?? game.folder) ? nil : root
    }

    /// The game's save as it is now; it may not exist yet. Nil before a build, unless it's in a save folder.
    public func save(of game: Game) -> URL? { save(of: game, root: playedSaveRoot(of: game)) }

    private func save(of game: Game, root: String?) -> URL? {
        if let root, let id = game.titleID {
            return SavePlace.save(in: URL(filePath: root, directoryHint: .isDirectory), titleID: id)
        }
        return game.buildFolder?.appending(path: "run/save", directoryHint: .isDirectory)
    }

    /// Before a play: brings the save to where this play keeps it, asks when both places have one, and goes on. Stops
    /// with the reason when the save folder can't be used: another save would look like lost progress.
    func settleSavePlace(_ game: Game, then play: @escaping @MainActor () -> Void) {
        let root = saveRoot(for: game)
        if let reason = root.flatMap(SavePlace.problem) { return refusePlay(game, reason) }
        let old = playedSaveRoot(of: game)
        guard let id = game.titleID?.uppercased(), old != root?.path,
            let from = save(of: game, root: old), let to = save(of: game, root: root?.path)
        else { return play() }
        if let old, !GameScanner.isDirectory(URL(filePath: old)), !missingSavesTold.contains(id) {
            missingSavesTold.insert(id)
            return refusePlay(
                game,
                "\(game.name) last saved in \(old), which isn\u{2019}t there. Connect its drive to bring the save along, or press Play again to go on without it."
            )
        }
        let comparison = SaveComparison(mac: SaveSet.files(from), device: SaveSet.files(to))
        if comparison.latest(.mac) == nil || comparison.isIdentical {
            savePlaces[id] = root?.path
            play()
        } else if comparison.latest(.device) == nil {
            moveSave(of: game, from: from, to: to, root: root?.path, then: play)
        } else {
            savePlaceQuestion = SavePlaceQuestion(
                game: game, old: from, new: to, root: root?.path, comparison: comparison)
        }
    }

    private func refusePlay(_ game: Game, _ reason: String) {
        problem = reason
        activity.record(.you, Job.Kind.play.actionTitle, subject: game.name, detail: reason, state: .failed)
    }

    /// Copies it off the main thread; a copy that fails stops the play, with both saves as they were.
    private func moveSave(
        of game: Game, from: URL, to: URL, root: String?, then play: @escaping @MainActor () -> Void
    ) {
        guard let id = game.titleID?.uppercased(), checkingCloudSaves.insert(game.id).inserted else { return }
        let start = Date.now
        Task {
            let failure = await Task.detached { () -> String? in
                do { try SavePlace.copy(from, to: to) } catch { return error.localizedDescription }
                return nil
            }.value
            checkingCloudSaves.remove(game.id)
            activity.record(
                .background, "Copy Save to Its New Place", subject: game.name,
                detail: failure ?? to.deletingLastPathComponent().path, state: failure == nil ? .done : .failed,
                since: start)
            if let failure {
                problem = "Could not copy \(game.name)\u{2019}s save to \(to.path): \(failure)"
                return
            }
            savePlaces[id] = root
            play()
        }
    }

    /// The player's answer; nil cancels the play.
    public func answerSavePlaceQuestion(_ choice: SavePlaceQuestion.Row?) {
        guard let question = savePlaceQuestion else { return }
        savePlaceQuestion = nil
        let game = question.game
        let said = switch choice {
        case .old: "the one in \(question.old.path)"
        case .new: "the one in \(question.new.path)"
        case .cancel, nil: "neither: didn't play"
        }
        activity.record(.you, "Choose Save", subject: game.name, detail: said)
        switch choice {
        case .old:
            moveSave(of: game, from: question.old, to: question.new, root: question.root) { [weak self] in
                self?.playSettled(game)
            }
        case .new:
            if let id = game.titleID?.uppercased() { savePlaces[id] = question.root }
            playSettled(game)
        case .cancel, nil: break
        }
    }

    /// The controller: up and down move through the rows, A answers, B doesn't play.
    func handleSavePlaceQuestion(_ command: Gamepad.Command) {
        guard var question = savePlaceQuestion else { return }
        let rows = SavePlaceQuestion.Row.allCases
        let index = rows.firstIndex(of: question.focus) ?? 0
        switch command {
        case .up, .left: question.focus = rows[max(0, index - 1)]
        case .down, .right: question.focus = rows[min(rows.count - 1, index + 1)]
        case .confirm: return answerSavePlaceQuestion(question.focus)
        case .back: return answerSavePlaceQuestion(nil)
        case .menu, .info: break
        }
        savePlaceQuestion = question
    }
}
