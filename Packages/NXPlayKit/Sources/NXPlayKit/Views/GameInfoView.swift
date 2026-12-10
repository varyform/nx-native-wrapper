import AppKit
import SwiftUI

/// Game › Get Info (⌘I), as Finder's: the game's facts, what it takes on disk (GameStorageSection) and what nxnative
/// says about it (ProfileNotesSection).
struct GameInfoView: View {
    let game: Game
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var builtWith: BuiltWith?

    var body: some View {
        VStack(spacing: 0) {
            // the game stays in view while its sections scroll
            header
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    GroupBox("General") { general.padding(6) }
                    GroupBox("Storage") { GameStorageSection(game: game).padding(6) }
                    GroupBox("nxnative") { ProfileNotesSection(game: game).padding(6) }
                }
                .padding(20)
            }
            Divider()
            HStack {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([game.folder]) }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 620, height: 700)
        .task(id: game.id) { builtWith = await library.builtWith(game) }
    }

    private var header: some View {
        HStack(spacing: 14) {
            GameIcon(url: library.icon(for: game))
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(game.name).font(.title2.bold()).textSelection(.enabled)
                Text(
                    [game.version.map { "Version \($0)" }, game.titleID, game.isSwitch2 ? "Switch 2" : nil]
                        .compactMap(\.self).joined(separator: " · ")
                )
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            }
        }
    }

    private var general: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
            row("Status", status)
            row("Game files", gameFiles)
            if !game.languages.isEmpty { row("Languages", languages) }
            if let warning = library.versionWarning(for: game) {
                GridRow {
                    Text("Version").foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                    Text(warning.help).foregroundStyle(.red).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let built { row("Built", built) }
            if let app = game.macAppURL {
                row(
                    "Mac app",
                    app.lastPathComponent
                        + (game.macAppOutdated ? " (older than the build: Play starts the build)" : ""))
            }
            if let ipa = game.ipaURL {
                row("IPA", ipa.lastPathComponent + (game.ipaGameFiles == nil ? "" : ", its game files apart"))
            }
            if let link = game.nxnativeLink { row("nxnative", checkout(link)) }
            if let added = game.added { row("Added", added.formatted(date: .abbreviated, time: .shortened)) }
            if let played = game.lastPlayed {
                row("Last played", played.formatted(date: .abbreviated, time: .shortened))
            }
            row("Folder", game.folder.path(percentEncoded: false))
            if let build = game.buildFolder, build.deletingLastPathComponent() != game.folder {
                row("Build folder", build.path(percentEncoded: false))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
            Text(value).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var status: String {
        let state =
            switch game.state {
            case .ready: "Built for the Mac"
            case .extracted: "Extracted, not built for the Mac yet"
            case .notExtracted: "Not built yet: the first play builds it"
            }
        return game.isKept ? state + ", kept (Keep This Build)" : state
    }

    /// What nxnative builds the game from: the file kinds in its folder, or where it plays from without them.
    private var gameFiles: String {
        if game.isDump { return "A dump of the game\u{2019}s files" }
        let kinds = GameScanner.children(of: game.folder)
            .filter { GameScanner.packageExtensions.contains($0.pathExtension.lowercased()) }
            .map { $0.pathExtension.uppercased() }
        guard !kinds.isEmpty else {
            return game.canBuildFromBuild
                ? "None: it plays and builds from what its build extracted"
                : "None: it plays from its build"
        }
        let counts: [String: Int] = kinds.reduce(into: [:]) { $0[$1, default: 0] += 1 }
        let counted: [String] = counts.keys.sorted().map { kind in
            let count = counts[kind] ?? 0
            return count == 1 ? kind : "\(count) \(kind)"
        }
        let copying = game.isCopying ? " (still being copied in)" : ""
        return counted.joined(separator: ", ") + copying
    }

    private var languages: String {
        game.languages.map { Locale.current.localizedString(forIdentifier: $0) ?? $0 }.joined(separator: ", ")
    }

    /// When the launcher was written, and the nxnative commit it came from.
    private var built: String? {
        guard game.state == .ready, let build = game.buildFolder,
            let date = (try? build.appending(path: GameScanner.launcherName)
                .resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        else { return nil }
        let when = date.formatted(date: .abbreviated, time: .shortened)
        return builtWith.map { "\(when), with nxnative \($0.hash) of \($0.date)" } ?? when
    }

    private func checkout(_ link: NXNativeLink) -> String {
        switch link {
        case .checkout(let path, let branch): "Its own checkout, \(path)" + (branch.map { " (\($0))" } ?? "")
        case .broken(let path): "A link to \(path), which isn\u{2019}t a checkout: it builds with the shared one"
        }
    }
}
