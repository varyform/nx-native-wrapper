import Foundation
import Testing

@testable import NXPlayKit

/// The global button map and a game's own, which its Mac app's launcher reads from the game's store (Library+ButtonMap).
extension GameSettingsTests {
    @Test func aGamesOwnButtonMapIsInItsStoreAndWinsOverTheGlobalOne() throws {
        let (library, game, store) = try library()
        #expect(library.buttonMap(for: game).isDefault)

        library.buttonMap = .swappedFaceButtons
        #expect(library.buttonMap(for: game) == .swappedFaceButtons)

        var own = ButtonMap()
        own[.zl] = .zr
        library.setOwnButtonMap(own, for: game)
        #expect(store.string(forKey: "launcher.DM_PAD_MAP") == "ZL=ZR")
        #expect(library.buttonMap(for: game) == own)

        // as the controller has them, over a global swap: a value the launcher takes, which changes nothing
        library.setOwnButtonMap(ButtonMap(), for: game)
        #expect(store.string(forKey: "launcher.DM_PAD_MAP") == "A=A")
        #expect(library.buttonMap(for: game).isDefault)

        store.set("A=Nope", forKey: "launcher.DM_PAD_MAP")  // one the host wouldn't take: the global map
        #expect(library.buttonMap(for: game) == .swappedFaceButtons)

        library.setOwnButtonMap(own, for: game)
        library.clearOwn(try #require(library.settingsLists[game.id]), for: game)
        #expect(store.object(forKey: "launcher.DM_PAD_MAP") == nil)
        #expect(library.ownButtonMap(for: game) == nil)

        library.buttonMap = ButtonMap()
        #expect(library.buttonMap(for: game).isDefault)
    }

    @Test func aBuildRemapsButtonsWhenItsHostNamesTheMap() throws {
        let (_, game, _) = try library()
        let host = try #require(game.buildFolder).appending(path: "tools/dmhost")
        try Data("\u{7F}ELF...DM_PAD_PRESS_TO_JOIN...".utf8).write(to: host)
        #expect(Library.hostTakesButtonMap(game) == false)

        try Data("...DM_KEYMAP\u{0}DM_PAD_MAP\u{0}...".utf8).write(to: host)
        #expect(Library.hostTakesButtonMap(game) == true)

        try FileManager.default.removeItem(at: host)
        #expect(Library.hostTakesButtonMap(game) == nil)
    }
}
