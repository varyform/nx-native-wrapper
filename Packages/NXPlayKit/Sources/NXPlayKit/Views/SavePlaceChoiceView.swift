import SwiftUI

/// Play's question when a game's saves go to another place and both places have one (Library+SavePlace.swift). In
/// Console Mode the controller moves the highlight.
struct SavePlaceChoiceView: View {
    let question: SavePlaceQuestion
    @Environment(Library.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                GameIcon(url: library.icon(for: question.game)).frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Which save should \(question.game.name) use?").font(.title2.bold())
                    Text(
                        "Its saves now go to another folder, which already has one. The save you don\u{2019}t choose is kept."
                    )
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: 8) {
                row(.old, "The Save It Played With", question.old, question.oldSaved, newer: question.oldIsNewer)
                row(.new, "The Save in the New Folder", question.new, question.newSaved, newer: !question.oldIsNewer)
            }
            DontPlayRow(highlighted: focused(.cancel)) { library.answerSavePlaceQuestion(nil) }
        }
        .padding(24)
        .frame(width: 520)
    }

    private func row(_ row: SavePlaceQuestion.Row, _ title: String, _ save: URL, _ date: Date?, newer: Bool) -> some View {
        SaveRow(
            title: title, detail: "\(SaveRow.saved(date)), in \((save.path as NSString).abbreviatingWithTildeInPath)",
            newer: newer, highlighted: focused(row)
        ) { library.answerSavePlaceQuestion(row) }
    }

    private func focused(_ row: SavePlaceQuestion.Row) -> Bool {
        library.showsControllerFocus && library.savePlaceQuestion?.focus == row
    }
}
