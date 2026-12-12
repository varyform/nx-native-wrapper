import Foundation

/// Favorite games: a section of their own above the others, in the grid and the list.
extension Library {
    public func isFavorite(_ game: Game) -> Bool { favorites.contains(game.id) }

    public func setFavorite(_ on: Bool, _ game: Game) {
        if on { favorites.insert(game.id) } else { favorites.remove(game.id) }
    }

    /// The library's sections, each in the library's order: the favorites, extracted or not, then the other games,
    /// then the ones still to extract.
    public func sections(of shown: [Game]) -> (favorites: [Game], games: [Game], notExtracted: [Game]) {
        let favorites = shown.filter(isFavorite)
        let others = shown.filter { !isFavorite($0) }
        return (favorites, others.filter(\.isExtracted), others.filter { !$0.isExtracted })
    }
}
