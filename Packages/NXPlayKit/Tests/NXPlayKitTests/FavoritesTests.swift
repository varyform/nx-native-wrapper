import Foundation
import Testing

@testable import NXPlayKit

/// A class, so each test's settings domain is removed when it ends.
@MainActor @Suite final class FavoritesTests {
    private var suites: [String] = []

    deinit {
        suites.forEach(removeTestDefaults)
    }

    private func defaults() -> UserDefaults {
        let suite = testDefaultsName()
        suites.append(suite)
        return UserDefaults(suiteName: suite)!
    }

    private func game(_ name: String, _ state: Game.State = .ready) -> Game {
        Game(
            folder: URL(filePath: "/games/\(name)"), name: name, titleID: nil, version: nil, languages: [],
            iconURL: nil, buildFolder: nil, ipaURL: nil, xcodeBuildFolder: nil, hasPackages: true, state: state)
    }

    @Test func favoritesHaveASectionAboveTheOthersAndAreRemembered() {
        let defaults = defaults()
        let library = Library(defaults: defaults, isScreenshot: true)
        let shown = [game("Alpha"), game("Bravo", .notExtracted), game("Charlie"), game("Delta", .notExtracted)]
        #expect(library.sections(of: shown).favorites.isEmpty)

        // one extracted, one not: both in Favorites, in the library's order
        library.setFavorite(true, shown[3])
        library.setFavorite(true, shown[2])
        let sections = library.sections(of: shown)
        #expect(sections.favorites.map(\.name) == ["Charlie", "Delta"])
        #expect(sections.games.map(\.name) == ["Alpha"])
        #expect(sections.notExtracted.map(\.name) == ["Bravo"])

        let next = Library(defaults: defaults, isScreenshot: true)
        #expect(next.isFavorite(shown[2]) && next.isFavorite(shown[3]) && !next.isFavorite(shown[0]))
        next.setFavorite(false, shown[2])
        #expect(Library(defaults: defaults, isScreenshot: true).favorites == [shown[3].id])
    }
}
