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
    /// An archive dropped from Finder goes in as Add Mod from Archive… adds it, the list outlined while it's over it;
    /// only while the mods show (on), as a drop on a settings tab would add a mod out of sight.
    func modArchiveDrop(for game: Game, on: Bool) -> some View {
        modifier(ModArchiveDrop(game: game, on: on))
    }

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
                coded.count == 1 ? "This Mod Has Code" : "These Mods Have Code",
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

    private var coded: [ModArchive.Mod] { unpacked?.mods.filter(\.hasCode) ?? [] }

    /// Plugins run as they are; patches change the game's code when nxnative builds it, which then runs natively too.
    private var pluginsMessage: String {
        let one = coded.count == 1
        let which =
            one
            ? "\u{201C}\(coded[0].name)\u{201D} has \(code(coded[0]))."
            : ListFormatter.localizedString(byJoining: coded.map { "\u{201C}\($0.name)\u{201D} (\(code($0)))" })
                + " have code."
        return which
            + " Code plugins run as native code inside the game, and code patches change the game\u{2019}s own code when it\u{2019}s built, which then runs the same way: with your user account\u{2019}s permissions and access to your files. Only install \(one ? "it" : "them") if you trust where \(one ? "it" : "they") came from."
    }

    private func code(_ mod: ModArchive.Mod) -> String {
        [
            mod.plugins.isEmpty ? nil : "code plugins: \(mod.plugins.joined(separator: ", "))",
            mod.patches.isEmpty ? nil : "code patches: \(mod.patches.joined(separator: ", "))",
        ].compactMap(\.self).joined(separator: "; ")
    }
}

private struct ModArchiveDrop: ViewModifier {
    let game: Game
    let on: Bool
    @Environment(Library.self) private var library
    /// A file is over the list, or over the drop zone that then covers it.
    @State private var overList = false
    @State private var overZone = false

    func body(content: Content) -> some View {
        if on { droppable(content) } else { content }
    }

    private func droppable(_ content: Content) -> some View {
        content
            .dropDestination(for: URL.self) { urls, _ in add(urls) } isTargeted: { overList = $0 }
            .overlay {
                // the zone takes the drop itself, so a mod row under the pointer doesn't catch the file instead
                if overList || overZone {
                    ModDropZone()
                        .dropDestination(for: URL.self) { urls, _ in add(urls) } isTargeted: { overZone = $0 }
                }
            }
            .animation(.easeOut(duration: 0.12), value: overList || overZone)
    }

    private func add(_ urls: [URL]) -> Bool {
        overList = false
        overZone = false
        // one at a time: an archive with code waits for its go-ahead, and the next would be turned away
        guard let archive = urls.first(where: ModArchive.isArchive) else { return false }
        Task { await library.addMods(fromArchive: archive, for: game) }
        return true
    }
}

/// Where a dragged archive goes: the whole list, tinted and outlined, saying what a drop does.
private struct ModDropZone: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        ZStack {
            shape.fill(.background.opacity(0.85))
            shape.fill(Color.accentColor.opacity(0.1))
            shape.strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
            VStack(spacing: 8) {
                Image(systemName: "archivebox").font(.system(size: 34))
                Text("Drop to Add Mod").font(.title3.weight(.semibold))
                Text(ModArchive.fileExtensions.map { ".\($0)" }.joined(separator: ", "))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.accentColor)
        }
        .padding(10)
        .transition(.opacity)
    }
}
