import Foundation
import Testing

@testable import NXPlayKit

/// The local user a game opens with (DM_USER), from nxnative's `<save>.users` (dm/host/hle_account_users.c).
extension GameSettingsTests {
    @Test func theRegistryReadsAsTheHostReadsIt() {
        let two = AccountUsers.parse("nxnative-users-1 05\n")
        #expect(two?.users.map(\.slot) == [1, 3])
        #expect(two?.users.map(\.name) == ["Player", "Player 3"])
        let named = AccountUsers.parse("nxnative-users-2 03\r\nname 2 Мия\n")
        #expect(named?.users.map(\.name) == ["Player", "Мия"])
        // what the host refuses: no user 1, a name in version 1, a name for a slot that isn't there, one twice
        for bad in [
            "nxnative-users-1 02\n", "nxnative-users-1 03\nname 2 A\n", "nxnative-users-2 01\nname 2 A\n",
            "nxnative-users-2 03\nname 2 A\nname 2 B\n", "nxnative-users-3 03\n", "nxnative-users-1 100\n", "",
        ] {
            #expect(AccountUsers.parse(bad) == nil, "\(bad)")
        }
        let save = URL(filePath: "/g/run/save", directoryHint: .isDirectory)
        #expect(AccountUsers.saveFolder(save, slot: 1) == save)
        #expect(AccountUsers.saveFolder(save, slot: 4).path == "/g/run/save_user4")
    }

    @Test func theChosenUserIsKeptWhereTheMacAppKeepsIt() throws {
        let (library, game, choices) = try library()
        #expect(library.accountUsers(for: game) == nil)
        #expect(library.accountUser(for: game) == 1)

        let run = try #require(game.buildFolder).appending(path: "run", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: run, withIntermediateDirectories: true)
        try Data("nxnative-users-2 05\nname 3 Sam\n".utf8).write(to: run.appending(path: "save.users"))
        #expect(library.accountUsers(for: game)?.users.map(\.name) == ["Player", "Sam"])

        library.setAccountUser(3, for: game)
        #expect(choices.string(forKey: "account.user") == "3")
        #expect(library.accountUser(for: game) == 3)
        // a user the save that plays doesn't have opens as user 1, as the host does
        let appSave = root.appending(path: "app/save", directoryHint: .isDirectory)
        #expect(library.accountUser(for: game, save: appSave) == 1)
        // Use Global Settings keeps it: it chooses whose saves, not how the game runs
        library.clearOwn(try #require(library.settingsLists[game.id]), for: game)
        #expect(library.accountUser(for: game) == 3)
        library.setAccountUser(1, for: game)
        #expect(choices.object(forKey: "account.user") == nil)
    }
}
