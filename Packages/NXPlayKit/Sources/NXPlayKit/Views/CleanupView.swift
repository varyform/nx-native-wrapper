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

    @FocusState private var searchFocused: Bool
    /// More would leave no room for a drive's name and figures in the smallest window.
    private static let drivesInARow = 3

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // the games folders' drives at once, their kinds filled in as the scan measures them
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 14), count: min(max(volumes.count, 1), Self.drivesInARow)),
                spacing: 14
            ) {
                ForEach(volumes) { StorageBar(volume: $0, measuring: cleanup.phase == .scanning || cleanup.isMeasuring) }
            }
            if cleanup.groups.isEmpty && cleanup.extras.isEmpty {
                empty
            } else {
                HStack(alignment: .top, spacing: 16) {
                    CleanupKinds(cleanup: cleanup) { Task { await rescan() } }
                        .frame(width: 320)
                    list
                }
                footer
            }
        }
        .padding(20)
        .searchable(text: $cleanup.search, placement: .toolbar, prompt: "Search Games")
        .searchFocused($searchFocused)
        // Find Games… (⌘F) is this search while the window is in front
        .focusedSceneValue(cleanup)
        .onChange(of: cleanup.searchRequests) { searchFocused = true }
        // no fixed height: the window can't get smaller than what's in it (the list keeps a few rows), which the
        // drives' bars made taller than a fixed minimum allowed for
        .frame(minWidth: 860)
        .task {
            cleanup.activity = library.activity
            await rescan()
        }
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

    private var list: some View {
        List {
            if !cleanup.shownExtras.isEmpty {
                Section {
                    ForEach(cleanup.shownExtras) { file in
                        FileRow(file: file, isOn: cleanup.selection.contains(file.url), unavailable: file.blocked) {
                            cleanup.toggle(file)
                        }
                    }
                } header: {
                    Text("Not one game's").font(.headline).foregroundStyle(.primary).padding(.vertical, 4)
                }
            }
            ForEach(cleanup.shownGroups) { group in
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
        .overlay {
            if cleanup.isSearching && cleanup.shownGroups.isEmpty { ContentUnavailableView.search(text: cleanup.search) }
        }
        .frame(minHeight: 280)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Selected: \(bytes(cleanup.selectedSize))").fontWeight(.medium)
                let hidden = cleanup.hiddenSelection.count
                if hidden > 0 {
                    Text("including \(hidden) item\(hidden == 1 ? "" : "s") the search doesn't show")
                        .foregroundStyle(.orange)
                }
                Spacer()
                let games = cleanup.shownGroups.count
                Text(
                    "\(bytes(cleanup.totalSize))\(cleanup.isMeasuring ? "… (measuring)" : "") in \(games) game\(games == 1 ? "" : "s")"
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
                " A game without its build goes back to Not Extracted: Extract builds it again from its game files, which takes as long as its first build. Its saves and cheats stay, as do its name and icon here."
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
        Divider()
        Button("Activity Log") { openWindow(id: ActivityView.windowID) }
            .keyboardShortcut("l", modifiers: [.command, .option])
    }
}
