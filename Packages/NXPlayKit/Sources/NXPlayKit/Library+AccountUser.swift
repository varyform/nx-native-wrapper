import Foundation

/// Which local user a game opens with (Game Settings' User): kept where nxnative's Mac launcher keeps its own User
/// choice, `account.user` in the game's store (SavedChoices), so the game's Mac app opens with the same user. Use
/// Global Settings leaves it, as the launcher's Reset to Tested Defaults does: it chooses whose saves, not how the game
/// runs.
extension Library {
    static let accountUserKey = "account.user"

    /// The game's users, when a game added more than user 1.
    public func accountUsers(for game: Game) -> AccountUsers? {
        _ = choicesRevision
        guard let save = game.buildFolder?.appending(path: "run/save", directoryHint: .isDirectory),
            let users = AccountUsers.read(save: save), users.users.count > 1
        else { return nil }
        return users
    }

    /// The user a play opens with: the one chosen while it's registered with the save that plays, else user 1.
    public func accountUser(for game: Game, save: URL? = nil) -> Int {
        _ = choicesRevision
        guard let id = game.titleID,
            let value = choicesStore(SavedChoices.domain(titleID: id))?.string(forKey: Self.accountUserKey),
            let slot = Int(value), (2...AccountUsers.maxUsers).contains(slot)
        else { return 1 }
        guard let save = save ?? game.buildFolder?.appending(path: "run/save", directoryHint: .isDirectory)
        else { return 1 }
        let users = AccountUsers.read(save: save)
        return users?.contains(slot) == true ? slot : 1
    }

    /// User 1 is no choice at all, as the launcher stores it.
    public func setAccountUser(_ slot: Int, for game: Game) {
        guard let id = game.titleID, let store = choicesStore(SavedChoices.domain(titleID: id)) else { return }
        if slot > 1 {
            store.set(String(slot), forKey: Self.accountUserKey)
        } else {
            store.removeObject(forKey: Self.accountUserKey)
        }
        choicesRevision += 1
    }
}
