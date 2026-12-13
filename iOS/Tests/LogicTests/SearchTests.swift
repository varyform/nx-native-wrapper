import Foundation
import Testing

@testable import NXPlayIOSLogic

/// The library's search field.
@Suite struct SearchTests {
    private func game(_ name: String, _ titleID: String? = "0100F2C0115B6000") -> RemoteGame {
        RemoteGame(
            id: name, name: name, titleID: titleID, version: nil, state: "ready", kept: false, canInstall: true,
            hasIcon: false, job: nil, expires: nil)
    }

    @Test func everyWordInTheNameIgnoringCaseAndAccents() {
        let zelda = game("The Legend of Zelda: Tears of the Kingdom")
        #expect(zelda.matches(""))
        #expect(zelda.matches("  "))
        #expect(zelda.matches("zelda"))
        #expect(zelda.matches("tears  kingdom"))
        #expect(!zelda.matches("zelda breath"))
        #expect(game("Pokémon Legends: Z-A").matches("pokemon"))
    }

    @Test func theStartOfTheTitleID() {
        #expect(game("Tears").matches("0100f2c"))
        #expect(!game("Tears").matches("f2c0115"))
        #expect(!game("Tears", nil).matches("0100"))
    }
}
