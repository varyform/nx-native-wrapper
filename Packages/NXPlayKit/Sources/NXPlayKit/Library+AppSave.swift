import Foundation

/// A play asking which save to use: the game's Mac app has a save of its own that differs from NX Play's. The other
/// save stays as it is. Console Mode answers it with the controller, so the highlighted row lives here.
public struct SaveQuestion: Identifiable, Sendable {
    public enum Row: CaseIterable, Sendable {
        case nxplay, app, newer, remember, cancel
    }

    public let game: Game
    public let appSave: AppSave
    public var focus: Row = .newer
    public var remember = false
    public var id: Game.ID { game.id }
}

/// Play with the Mac app's own save, or NX Play's (issue #8): asked while the two differ, unless the player said not
/// to ask again for the game.
extension Library {
    public func play(_ game: Game) {
        guard !isBusy(game) else { return }
        guard !checkingCloudSaves.contains(game.id) else { return }
        settleSavePlace(game) { [weak self] in self?.playSettled(game) }
    }

    /// A play whose save is where it belongs (Library+SavePlace.swift): the Mac app's own may still differ from it.
    func playSettled(_ game: Game) {
        guard let appSave = AppSave(game: game, save: save(of: game)) else { return playChecked(game, appSave: nil) }
        if let choice = saveChoices[appSave.titleID] {
            playChecked(game, appSave: appSave.usesApp(choice) ? appSave.folder : nil)
        } else if appSave.needsChoice {
            saveQuestion = SaveQuestion(game: game, appSave: appSave)
        } else {
            playChecked(game, appSave: nil)
        }
    }

    /// The choice kept for the game with "Don't ask again".
    public func saveChoice(for game: Game) -> SaveChoice? {
        game.titleID.flatMap { saveChoices[$0.uppercased()] }
    }

    /// Game Settings › Ask Again.
    public func forgetSaveChoice(for game: Game) {
        guard let id = game.titleID?.uppercased() else { return }
        saveChoices[id] = nil
    }

    /// The player's answer; nil cancels the play.
    public func answerSaveQuestion(_ choice: SaveChoice?) {
        guard let question = saveQuestion else { return }
        saveQuestion = nil
        let said = switch choice {
        case .nxplay?: "NX Play's"
        case .app?: "the Mac app's"
        case .newer?: "the newer one"
        case nil: "neither: didn't play"
        }
        activity.record(.you, "Choose Save", subject: question.game.name, detail: said)
        guard let choice else { return }
        if question.remember { saveChoices[question.appSave.titleID] = choice }
        playChecked(question.game, appSave: question.appSave.usesApp(choice) ? question.appSave.folder : nil)
    }

    /// The controller: up and down move through the rows, A picks the save, ticks "Don't ask again" or doesn't play,
    /// B doesn't play.
    func handleSaveQuestion(_ command: Gamepad.Command) {
        guard var question = saveQuestion else { return }
        let rows = SaveQuestion.Row.allCases
        let index = rows.firstIndex(of: question.focus) ?? 0
        switch command {
        case .up, .left: question.focus = rows[max(0, index - 1)]
        case .down, .right: question.focus = rows[min(rows.count - 1, index + 1)]
        case .confirm:
            switch question.focus {
            case .nxplay: return answerSaveQuestion(.nxplay)
            case .app: return answerSaveQuestion(.app)
            case .newer: return answerSaveQuestion(.newer)
            case .remember: question.remember.toggle()
            case .cancel: return answerSaveQuestion(nil)
            }
        case .back: return answerSaveQuestion(nil)
        case .menu, .info: break
        }
        saveQuestion = question
    }
}
