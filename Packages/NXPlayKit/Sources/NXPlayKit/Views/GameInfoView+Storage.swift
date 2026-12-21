import AppKit
import SwiftUI

/// Get Info's storage: a bar of the game's parts, as Free Up Space draws a volume's, and each part with its size. What
/// Free Up Space can remove comes first; then what it keeps, the player's own.
struct GameStorageSection: View {
    let game: Game
    @Environment(Library.self) private var library
    @Environment(\.openWindow) private var openWindow
    @State private var sizes: GameSizes?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let sizes {
                if sizes.parts.isEmpty {
                    Text("Nothing on disk yet.").foregroundStyle(.secondary)
                } else {
                    bar(sizes)
                    ForEach(sizes.parts) { row($0) }
                    Divider()
                    HStack(alignment: .firstTextBaseline) {
                        Text("Total").fontWeight(.medium)
                        Spacer()
                        Text(bytes(sizes.total)).fontWeight(.medium).monospacedDigit()
                    }
                    if sizes.removable > 0 {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Free Up Space can give back up to \(bytes(sizes.removable)), and keeps the rest.")
                                .font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("Free Up Space\u{2026}") { openWindow(id: CleanupView.windowID) }
                                .controlSize(.small)
                        }
                    }
                }
            } else {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Measuring\u{2026}").foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // measured again when the game changes under the sheet (a build, a removed IPA)
        .task(id: game) { sizes = await library.measureSizes(of: game) }
    }

    /// Each part's share of the width, a point apart; a sliver still shows.
    private func bar(_ sizes: GameSizes) -> some View {
        GeometryReader { geometry in
            let total = max(1, Double(sizes.total))
            let room = max(0, geometry.size.width - CGFloat(sizes.parts.count - 1))
            HStack(spacing: 1) {
                ForEach(sizes.parts) { part in
                    Rectangle().fill(part.kind.color)
                        .frame(width: max(2, room * Double(part.size) / total))
                        .help("\(part.kind.title): \(bytes(part.size))")
                }
            }
        }
        .frame(height: 14)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func row(_ part: GameSizes.Part) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(part.kind.color).frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 1) {
                Text(part.kind.title)
                if let caption = part.kind.caption {
                    Text(caption).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(bytes(part.size)).monospacedDigit().foregroundStyle(.secondary)
            if let url = part.url {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Show in Finder")
            }
        }
    }

    private func bytes(_ size: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

extension GameSizes.Kind {
    var title: String {
        switch self {
        case .gameFiles: "Game files"
        case .build: "Build"
        case .shaderCache: "Shader compile cache"
        case .obsolete: "No longer used"
        case .ipa: "IPA"
        case .xcodeBuild: "Xcode build"
        case .installCopies: "Device install copies"
        case .macApp: "Mac app"
        case .saves: "Saves"
        case .cheats: "Cheats"
        case .sdCard: "SD card"
        case .playShaders: "Shaders compiled while playing"
        case .mods: "Mods"
        case .screenshots: "Screenshots"
        }
    }

    var caption: String? {
        switch self {
        case .build: "The extracted and built game: the next play builds it again from the game files"
        case .shaderCache: "A rebuild compiles from it; the game plays without it"
        case .obsolete: "Put aside by nxnative or replaced by a newer update, read by nothing"
        case .xcodeBuild: "Kept to make the next Install on Device quick"
        case .installCopies: "Kept by Xcode\u{2019}s device service on this Mac"
        case .macApp: "Only what it doesn\u{2019}t share with the build (APFS clones)"
        case .sdCard: "Files the game or a mod keeps on its SD card"
        case .playShaders: "Every later build adds them"
        case .screenshots: "In Pictures › nxnative"
        default: nil
        }
    }

    /// Free Up Space's colours for what it removes; the player's own in other ones.
    var color: Color {
        switch self {
        case .gameFiles: CleanupKind.gameFiles.color
        case .build: CleanupKind.builds.color
        case .shaderCache: CleanupKind.shaderCaches.color
        case .obsolete: CleanupKind.obsolete.color
        case .ipa: CleanupKind.ipas.color
        case .xcodeBuild: CleanupKind.xcodeBuilds.color
        case .installCopies: CleanupKind.installCopies.color
        case .macApp: CleanupKind.macApps.color
        case .saves: .cyan
        case .cheats: .brown
        case .sdCard: .teal
        case .playShaders: .gray
        case .mods: .pink
        case .screenshots: Color(nsColor: .tertiaryLabelColor)
        }
    }
}
