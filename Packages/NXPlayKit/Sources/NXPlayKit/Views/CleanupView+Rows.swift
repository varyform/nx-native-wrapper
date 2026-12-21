import SwiftUI

/// A checkbox with AppKit's mixed state (nil): a dash when some, not all, are selected.
struct Checkbox: View {
    let state: Bool?
    let toggle: () -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { state == true }, set: { _ in toggle() })) { EmptyView() }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .overlay {
                if state == nil {
                    RoundedRectangle(cornerRadius: 1).fill(.primary).frame(width: 8, height: 2)
                        .allowsHitTesting(false)
                }
            }
    }
}

struct GroupHeader: View {
    let group: CleanupGroup
    let selected: Bool?
    let disabled: Bool
    let toggle: () -> Void
    @Environment(Library.self) private var library

    var body: some View {
        HStack(spacing: 10) {
            Checkbox(state: selected, toggle: toggle)
                .disabled(disabled)
            GameIcon(url: library.icon(for: group.game)).frame(width: 28, height: 28)
            Text(group.game.name).font(.headline).foregroundStyle(.primary)
            Spacer()
            Text(
                ByteCountFormatter.string(fromByteCount: group.size, countStyle: .file)
                    + (group.files.contains(where: \.measuring) ? "…" : "")
            )
            .font(.headline.monospacedDigit())
            .foregroundStyle(.primary)
        }
        .padding(.vertical, 4)
    }
}

struct FileRow: View {
    let file: CleanupFile
    let isOn: Bool
    /// Why it can't be picked now: blocked, or in conflict with what's picked.
    let unavailable: String?
    let toggle: () -> Void

    var body: some View {
        HStack {
            Toggle(isOn: Binding(get: { isOn }, set: { _ in toggle() })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).lineLimit(1).truncationMode(.middle)
                    if let caption {
                        Text(caption).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .toggleStyle(.checkbox)
            .disabled(unavailable != nil && !isOn)
            Spacer()
            Badge(text: file.kind.title, color: unavailable == nil ? .secondary : .gray)
            Group {
                // a big folder takes a while: its last size with a spinner, or the spinner alone
                if file.measuring {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        if file.size > 0 {
                            Text(
                                ByteCountFormatter.string(
                                    fromByteCount: file.size, countStyle: .file))
                        }
                    }
                } else {
                    Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                }
            }
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(minWidth: 64, alignment: .trailing)
        }
        .padding(.leading, 26)
        .help(file.url.path)
    }

    private var title: String {
        switch file.role {
        case .xcodeBuild: "Xcode build (for Install on Device)"
        case .build: "Build (\(file.url.lastPathComponent))"
        case .shaderCache: "Shader compile cache (\(file.url.lastPathComponent))"
        case .obsolete: "No longer used (obsolete)"
        case .oldVersion: "Older extracted version (\(file.url.lastPathComponent))"
        case .installCopies: "Device install copies (\(file.url.lastPathComponent))"
        case .metalState: "Metal's pipeline capture leftovers (com.apple.gpuarchiver)"
        default: file.url.lastPathComponent
        }
    }

    /// Why it can't go, or where an extra copy comes from.
    private var caption: String? {
        if let unavailable, !isOn { return unavailable }
        let build = file.url.deletingLastPathComponent().deletingLastPathComponent()
            .lastPathComponent
        return switch file.role {
        case .converted: "Converted from NSZ by the build, in \(build)/nsp"
        case .build: "The extracted and built game; its saves and cheats stay"
        case .shaderCache:
            "\(file.url.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().lastPathComponent)/shader/cache: the game plays without it"
        case .obsolete:
            "\(file.url.deletingLastPathComponent().lastPathComponent)/obsolete: put aside by nxnative, read by nothing"
        case .oldVersion: "\(build)/extract: the game runs from a newer update"
        case .xcodeBuild:
            "\(file.url.deletingLastPathComponent().lastPathComponent)/xcode-derived-data: a full copy of the game"
        case .macApp: "Made of APFS clones of the build: the size is what only the app takes"
        case .installCopies: "Kept by Xcode's device service, on this Mac's disk: the next install copies the whole game"
        case .metalState: "Folders untouched for a day, in the user cache folder; Metal makes new ones as games run"
        case .leftover:
            file.url.lastPathComponent.hasSuffix("_survey")
                ? "nxnative's survey of a game no longer there" : "Left by a move that stopped"
        default: nil
        }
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
            "Old shader libraries, compile caches and pipeline files nxnative put aside after a rebuild or a play, and the extracted game of updates you've since replaced. Nothing reads them again. A successful build removes earlier put-aside files, never the old updates."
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
