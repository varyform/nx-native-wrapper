import SwiftUI

extension GameGrid {
    enum Arrow: Sendable { case left, right, up, down }

    /// How many cards a row of `width` holds: what the adaptive column does with the same numbers.
    nonisolated static func columnCount(width: CGFloat) -> Int {
        let spacing = artworkGap - 2 * cardInset
        return max(1, Int((width + spacing) / (cardWidth + spacing)))
    }

    /// The card an arrow moves to, as Finder's icon view moves: left and right through every card in order, up and
    /// down a row in the same column. Down from a short last row's gap goes to the section's last card; past a
    /// section's edge, to the same column of the next section's first row (or the previous one's last). Nothing
    /// selected: the first card.
    nonisolated static func step(
        from selection: Game.ID?, _ arrow: Arrow, sections: [[Game.ID]], columns: Int
    ) -> Game.ID? {
        let sections = sections.filter { !$0.isEmpty }
        let all = sections.flatMap(\.self)
        guard let selection, let flat = all.firstIndex(of: selection),
            let s = sections.firstIndex(where: { $0.contains(selection) }),
            let i = sections[s].firstIndex(of: selection)
        else { return all.first }
        let games = sections[s], column = i % columns
        switch arrow {
        case .left: return all[max(0, flat - 1)]
        case .right: return all[min(all.count - 1, flat + 1)]
        case .up:
            if i >= columns { return games[i - columns] }
            guard s > 0 else { return selection }
            let above = sections[s - 1], lastRow = (above.count - 1) / columns * columns
            return above[min(lastRow + column, above.count - 1)]
        case .down:
            if i + columns < games.count { return games[i + columns] }
            if i / columns < (games.count - 1) / columns { return games.last }
            guard s + 1 < sections.count else { return selection }
            let below = sections[s + 1]
            return below[min(column, below.count - 1)]
        }
    }
}

/// The grid takes the arrow keys: from the start, once a card is clicked and when the search field lets go. Without
/// this the keys found no one and macOS beeped.
struct GridKeys: ViewModifier {
    @Environment(Library.self) private var library
    let sections: [[Game.ID]]
    @FocusState private var focused: Bool
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .focusable()
            .focused($focused)
            .focusEffectDisabled()
            .simultaneousGesture(TapGesture().onEnded { focused = true })
            .onAppear { focused = true }
            .onChange(of: library.gridFocusRequests) { focused = true }
            // Esc in the grid ends a search, as it does in the field
            .onKeyPress(.escape) {
                library.search = ""
                return .handled
            }
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                let arrow: GameGrid.Arrow =
                    switch press.key {
                    case .leftArrow: .left
                    case .rightArrow: .right
                    case .upArrow: .up
                    default: .down
                    }
                // the grid's own width, inside its margins
                let columns = GameGrid.columnCount(width: width - 2 * (GameGrid.margin - GameGrid.cardInset))
                library.selection = GameGrid.step(
                    from: library.selection, arrow, sections: sections, columns: columns)
                return .handled
            }
    }
}
