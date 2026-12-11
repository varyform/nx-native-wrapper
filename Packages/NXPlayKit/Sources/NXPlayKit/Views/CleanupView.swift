import SwiftUI

/// Tools › Free Up Space: every removable file and folder per game with its size, selectable one by one, per
/// game or per kind, and deleted only after a typed confirmation.
public struct CleanupView: View {
    public static let windowID = "free-up-space"

    @Environment(Library.self) private var library
    @State private var cleanup = Cleanup(
        cache: SizeCache(), installCopies: DeviceInstallCopies.folder, metalState: MetalLeftovers.folder)
    @State private var volumes: [CleanupVolume] = []
    /// The files the bars were last worked out for, nil before the first time: the bars lag the sizes while each
    /// file's volume is looked up.
    @State private var volumesFiles: [CleanupFile]?

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Free Up Space").font(.title2.bold())
            // the games folders' drives at once, their kinds filled in as the scan measures them
            ForEach(volumes) { StorageBar(volume: $0, measuring: cleanup.phase == .scanning || cleanup.isMeasuring) }
            if cleanup.groups.isEmpty && cleanup.extras.isEmpty {
                empty
            } else {
                kinds
                list
                footer
            }
        }
        .padding(20)
        // no fixed height: the window can't get smaller than what's in it (the list keeps a few rows), which the
        // drives' bars made taller than a fixed minimum allowed for
        .frame(minWidth: 680)
        .task { await rescan() }
        #if DEBUG
            // the README screenshot waits for the bars' colours: the drive measured, then each file's volume looked up
            .onChange(
                of: cleanup.phase == .scanning || cleanup.isMeasuring || volumesFiles != cleanup.files, initial: true
            ) { Screenshots.measuring = $1 }
        #endif
        // which volume each file is on asks the file system: off the main thread, as the sizes come in. The bars
        // follow at most every 0.4 s, so they fill in as the scan measures, as System Settings' do. A task restarted
        // for each new size threw away the lookup still running, which a few thousand files outlast, and left the
        // bars grey until the end.
        .task {
            while !Task.isCancelled {
                let files = cleanup.files
                if files != volumesFiles {
                    // the Mac's own drive too: Xcode builds, install copies, Mac apps and Metal's leftovers are
                    // there; and the build folder's (Library.buildRoot), before its builds are measured
                    let roots =
                        library.roots
                        + [library.buildRoot, FileManager.default.homeDirectoryForCurrentUser].compactMap(\.self)
                    volumes = await Task.detached { Cleanup.volumes(of: files, also: roots) }.value
                    volumesFiles = files
                }
                try? await Task.sleep(for: .seconds(0.4))
            }
        }
        // the main window refreshes the library when the app comes back to the front: a game added or gone
        // rescans here through that, and coming back costs no second refresh and no measuring everything again
        .onChange(of: library.games) { Task { await rescan() } }
    }

    @ViewBuilder private var empty: some View {
        if cleanup.phase == .scanning {
            ProgressView("Measuring…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView(
                "Nothing to Remove", systemImage: "externaldrive",
                description: Text(
                    library.roots.isEmpty
                        ? "Add a games folder first."
                        : "No game files, builds, IPAs or Xcode builds in your games folders."
                )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// One row per kind: select it everywhere, its total, and what deleting it costs.
    private var kinds: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            ForEach(CleanupKind.allCases) { kind in
                let files = cleanup.files(kind)
                GridRow {
                    Checkbox(state: cleanup.isSelected(kind)) { cleanup.toggle(kind) }
                        .disabled(
                            files.allSatisfy {
                                !cleanup.isAvailable($0) && !cleanup.selection.contains($0.url)
                            })
                    Text(kind.title).fontWeight(.medium)
                    Text(
                        bytes(cleanup.size(kind)) + (files.contains(where: \.measuring) ? "…" : "")
                    )
                    .monospacedDigit()
                    .foregroundStyle(files.isEmpty ? .tertiary : .primary)
                    .gridColumnAlignment(.trailing)
                    if kind == .installCopies, cleanup.installCopiesHidden {
                        fullDiskAccess
                    } else {
                        Text(kind.note).font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    /// The device service's folder is open only to apps with Full Disk Access.
    private var fullDiskAccess: some View {
        HStack(spacing: 6) {
            Text("NX Play needs Full Disk Access to see them.")
            Button("Give Access…") {
                FullDiskAccessGuide.shared.show { Task { await rescan() } }
            }
            .buttonStyle(.link)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    private var list: some View {
        List {
            if !cleanup.extras.isEmpty {
                Section {
                    ForEach(cleanup.extras) { file in
                        FileRow(file: file, isOn: cleanup.selection.contains(file.url), unavailable: file.blocked) {
                            cleanup.toggle(file)
                        }
                    }
                } header: {
                    Text("Not one game's").font(.headline).foregroundStyle(.primary).padding(.vertical, 4)
                }
            }
            ForEach(cleanup.groups) { group in
                Section {
                    ForEach(group.files) { file in
                        FileRow(
                            file: file, isOn: cleanup.selection.contains(file.url),
                            unavailable: file.blocked ?? cleanup.conflict(file)
                        ) {
                            cleanup.toggle(file)
                        }
                    }
                } header: {
                    GroupHeader(
                        group: group, selected: cleanup.isSelected(group),
                        disabled: group.files.allSatisfy {
                            !cleanup.isAvailable($0) && !cleanup.selection.contains($0.url)
                        }
                    ) {
                        cleanup.toggle(group)
                    }
                }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: false))
        .frame(minHeight: 160)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Selected: \(bytes(cleanup.selectedSize))").fontWeight(.medium)
                Spacer()
                Text(
                    "\(bytes(cleanup.totalSize))\(cleanup.isMeasuring ? "… (measuring)" : "") in \(cleanup.groups.count) game\(cleanup.groups.count == 1 ? "" : "s")"
                )
                .foregroundStyle(.secondary)
            }
            Label(warning, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            switch cleanup.phase {
            case .done(let count, let size):
                Label(
                    "Removed \(count) item\(count == 1 ? "" : "s"), freed \(bytes(size)).",
                    systemImage: "checkmark.circle.fill"
                )
                .foregroundStyle(.green)
            case .failed(let message):
                Label(message, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
            default:
                EmptyView()
            }
            HStack {
                TextField("Type “\(Cleanup.phrase)” to confirm", text: $cleanup.confirmation)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)
                    .onSubmit(delete)
                if cleanup.phase == .deleting || cleanup.phase == .scanning {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                Button(role: .destructive, action: delete) {
                    Text(
                        cleanup.selection.isEmpty
                            ? "Delete" : "Delete \(bytes(cleanup.selectedSize))")
                }
                .disabled(!cleanup.canDelete)
            }
        }
    }

    /// The full caveat once game files are in the selection: they are the only thing that cannot be made again.
    private var warning: String {
        let kinds = Set(cleanup.selectedFiles.map(\.kind))
        var text = "Deleted for good, not moved to the Trash."
        if kinds.contains(.gameFiles) {
            text +=
                " Without its game files, a game builds from what its build extracted of them: nxnative updates, Build IPA and Install on Device go on as before, but a new update or DLC of the game needs them back. If this folder holds your only copy of a game, keep a backup elsewhere."
        }
        if kinds.contains(.shaderCaches) {
            text +=
                " A game without its shader compile cache plays as before, but its next rebuild compiles every shader again, which can take hours for a big game."
        }
        if kinds.contains(.builds) {
            text +=
                " A game without its build is built again from its game files the next time you play it, which takes as long as its first build. Its saves and cheats stay."
        }
        return text
    }

    private func rescan() async {
        let busy = Set(library.games.filter(library.isBusy).map(\.id))
        await cleanup.scan(games: library.games, busy: busy, buildRoots: library.scannedBuildRoots)
    }

    private func delete() {
        guard cleanup.canDelete else { return }
        Task {
            await rescan()  // a game that started building meanwhile is no longer selectable
            await library.inFlight { await cleanup.delete() }
            library.refresh()
            await rescan()
        }
    }

    private func bytes(_ size: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

extension CleanupKind {
    var title: LocalizedStringKey {
        switch self {
        case .gameFiles: "Game files"
        case .builds: "Builds"
        case .shaderCaches: "Shader compile caches"
        case .obsolete: "No longer used"
        case .ipas: "IPAs"
        case .xcodeBuilds: "Xcode builds"
        case .installCopies: "Device install copies"
        case .macApps: "Mac apps"
        case .metalState: "Metal's leftovers"
        case .leftovers: "Left in the build folder"
        }
    }

    var note: LocalizedStringKey {
        switch self {
        case .gameFiles:
            "NSP, NSZ, XCI, XCZ, NUP of games built for the Mac: they keep playing, but can't be rebuilt."
        case .builds: "Play builds them again from the game files; saves and cheats stay."
        case .shaderCaches:
            "The compiled shaders a rebuild starts from. Games play without them; the next rebuild compiles every shader again."
        case .obsolete:
            "Old shader libraries, compile caches and pipeline files nxnative put aside after a rebuild or a play. Nothing reads them again; a successful build removes the earlier ones, but keeps its own until the next."
        case .ipas: "Build IPA makes them again."
        case .xcodeBuilds: "Install on Device makes them again; the next install takes longer."
        case .installCopies:
            "Kept on this Mac by Xcode's device service, one per device, for a faster next install. Without them, Install on Device copies the whole game."
        case .macApps:
            "Make Mac App makes them again. Their own saves, in ~/Library/Application Support/nxnative, stay."
        case .metalState:
            "Compiler state Metal keeps for each game run's pipeline capture and never removes. Nothing reads it again; only folders untouched for a day go."
        case .leftovers:
            "Surveys of games no longer there, and what a stopped move left. Nothing reads them again."
        }
    }
}

/// The Tools menu (openWindow needs a view's environment).
public struct ToolsMenu: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(Library.self) private var library

    public init() {}

    public var body: some View {
        Button("Update All Builds…") { library.showsUpdateAll = true }
            .disabled(library.updatableGames.isEmpty)
        // as Xcode's Clean Build Folder; ⌥ and ⌃ stay out of it
        Button("Free Up Space…") { openWindow(id: CleanupView.windowID) }
            .keyboardShortcut("k", modifiers: [.command, .shift])
    }
}
