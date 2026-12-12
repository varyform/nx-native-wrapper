import SwiftUI

/// The favorites first, then the extracted games, with their icons, then the ones still to extract. Each in the
/// library's order.
struct GameGrid: View {
    @Environment(Library.self) private var library

    /// A card pads its content by `cardInset` for its selection highlight: the grid sits that much further out, so the
    /// artwork lines up with the section title (the highlight reaches into the margin, as in Photos), and the cards'
    /// spacing is what's left of the gap between two artworks.
    nonisolated static let margin = 20.0
    nonisolated static let cardInset = 8.0
    nonisolated static let artworkGap = 24.0
    nonisolated static let cardWidth = 176.0

    private let columns = [
        GridItem(
            .adaptive(minimum: cardWidth, maximum: 216), spacing: artworkGap - 2 * cardInset,
            alignment: .top)
    ]

    @State private var position = ScrollPosition(edge: .top)

    var body: some View {
        let shown = library.shownGames
        let (favorites, extracted, remaining) = library.sections(of: shown)
        let icons = library.games.compactMap(library.icon(for:))
        ScrollViewReader { proxy in
            ScrollView {
                if library.games.isEmpty {
                    ContentUnavailableView(
                        "No Games",
                        systemImage: "gamecontroller",
                        description: Text("No subfolder here holds NSP, NSZ, XCI, XCZ or NUP files.")
                    )
                    .padding(.top, 40)
                } else if shown.isEmpty {
                    NoShownGames()
                        .padding(.top, 40)
                } else {
                    LazyVStack(alignment: .leading, spacing: 28) {
                        if !favorites.isEmpty {
                            section("Favorites", favorites, showsOrder: true)
                        }
                        if !extracted.isEmpty {
                            section("Games", extracted, showsOrder: favorites.isEmpty)
                        }
                        if !remaining.isEmpty {
                            section(
                                "Not Extracted", remaining, extractAll: true,
                                showsOrder: favorites.isEmpty && extracted.isEmpty)
                        }
                    }
                    .padding(.vertical, Self.margin)
                    .padding(.horizontal, Self.margin - Self.cardInset)
                }
            }
            .scrollPosition($position)
            .modifier(GridKeys(sections: [favorites.map(\.id), extracted.map(\.id), remaining.map(\.id)]))
            .background(.background)
            // ahead of scrolling, so no card shows up before its icon
            .task(id: icons) {
                for url in icons where !Task.isCancelled {
                    _ = await IconCache.loadThumbnail(at: url)
                }
            }
            // a controller moves the selection: keep it in view
            .onChange(of: library.selection) {
                withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(library.selection) }
            }
            // a shorter list from the bottom of a long one would leave its games above, out of sight
            .onChange(of: library.search) { position.scrollTo(edge: .top) }
            .onChange(of: library.filter) { position.scrollTo(edge: .top) }
            .onChange(of: library.genre) { position.scrollTo(edge: .top) }
        }
    }

    private func section(
        _ title: LocalizedStringKey, _ games: [Game], extractAll: Bool = false, showsOrder: Bool = false
    )
        -> some View
    {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.title3.bold())
                Text("\(games.count)").foregroundStyle(.secondary)
                if showsOrder { ShownOrder() }
                Spacer()
                if extractAll {
                    Button("Extract All") { library.extractAll() }
                        .disabled(library.extractableGames.isEmpty)
                }
            }
            .padding(.horizontal, Self.cardInset)
            LazyVGrid(columns: columns, alignment: .leading, spacing: Self.artworkGap - 2 * Self.cardInset) {
                ForEach(games) { game in
                    GameCard(
                        game: game, job: library.job(for: game),
                        isSelected: library.selection == game.id
                    )
                    .id(game.id)
                }
            }
        }
    }
}
