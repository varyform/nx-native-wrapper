import SwiftUI
import UniformTypeIdentifiers

/// Add Mod from Archive… in Game Settings' mods (Library+ModArchive.swift): the header's button, which a spinner takes
/// the place of while the archive unpacks.
struct ModArchiveButton: View {
    let game: Game
    @Environment(Library.self) private var library

    var body: some View {
        if library.modArchives[game.id] == .adding {
            HStack(spacing: 4) {
                ProgressView().controlSize(.small)
                Text("Adding\u{2026}")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        } else {
            Button("Add Mod from Archive\u{2026}") { add() }
                .buttonStyle(.link)
                .font(.callout)
        }
    }

    private func add() {
        let types = ModArchive.fileExtensions.compactMap { UTType(filenameExtension: $0) }
        guard let archive = PathPicker.choose(fileOf: types) else { return }
        Task { await library.addMods(fromArchive: archive, for: game) }
    }
}

extension View {
    /// The go-ahead for an archive's code plugins, and how adding it went. The section's own alerts: the library's
    /// would wait until Game Settings closes.
    func modArchiveAlerts(for game: Game) -> some View {
        modifier(ModArchiveAlerts(game: game))
    }
}

private struct ModArchiveAlerts: ViewModifier {
    let game: Game
    @Environment(Library.self) private var library

    func body(content: Content) -> some View {
        content
            .alert(
                coded.count == 1 ? "This Mod Has Code Plugins" : "These Mods Have Code Plugins",
                isPresented: Binding(
                    get: { unpacked != nil },
                    set: { if !$0 { library.finishAddingMods(for: game, install: false) } }),
                presenting: unpacked
            ) { _ in
                // destructive, so Cancel is the default button
                Button("Install Anyway", role: .destructive) { library.finishAddingMods(for: game, install: true) }
                Button("Cancel", role: .cancel) { library.finishAddingMods(for: game, install: false) }
            } message: { _ in
                Text(pluginsMessage)
            }
            .alert(
                notice?.title ?? "",
                isPresented: Binding(
                    get: { notice != nil }, set: { if !$0 { library.dismissModArchiveNotice(for: game) } })
            ) {
                Button("OK") {}
            } message: {
                Text(notice?.message ?? "")
            }
    }

    private var unpacked: ModArchive.Unpacked? {
        guard case .confirming(let unpacked) = library.modArchives[game.id] else { return nil }
        return unpacked
    }

    private var notice: (title: String, message: String)? {
        guard case .done(let title, let message) = library.modArchives[game.id] else { return nil }
        return (title, message)
    }

    private var coded: [ModArchive.Mod] { unpacked?.mods.filter { !$0.plugins.isEmpty } ?? [] }

    private var pluginsMessage: String {
        let one = coded.count == 1
        let which =
            one
            ? "\u{201C}\(coded[0].name)\u{201D} has code plugins: \(coded[0].plugins.joined(separator: ", "))."
            : ListFormatter.localizedString(
                byJoining: coded.map { "\u{201C}\($0.name)\u{201D} (\($0.plugins.joined(separator: ", ")))" })
                + " have code plugins."
        return which
            + " They run as native code inside the game, with your user account\u{2019}s permissions and access to your files. Only install \(one ? "it" : "them") if you trust where \(one ? "it" : "they") came from."
    }
}
