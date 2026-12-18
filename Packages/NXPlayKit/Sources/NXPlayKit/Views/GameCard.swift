import SwiftUI

struct GameCard: View {
    let game: Game
    let job: Job?
    let isSelected: Bool
    @Environment(Library.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // the artwork on its own: the badges and the build's progress are under the name
            GameIcon(url: library.icon(for: game))
                .help(help)
            VStack(alignment: .leading, spacing: 3) {
                Text(game.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .help(help)
                // a build's bar in the subtitle's place, which keeps its height: the card doesn't grow or shrink as
                // builds start and end
                subtitleLine
                    .opacity(progress == nil ? 1 : 0)
                    .overlay {
                        if let progress { CardProgressBar(fraction: progress).help(help) }
                    }
            }
            // help on the name and the bar alone: a container's help hides the badges' own
            GameStatus(game: game, job: job)
        }
        .padding(GameGrid.cardInset)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(
                isSelected ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14).strokeBorder(
                isSelected ? Color.accentColor : .clear, lineWidth: 2)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture(count: 2) { library.primaryAction(for: game) }
        .simultaneousGesture(TapGesture().onEnded { library.selection = game.id })
        .contextMenu { GameActions(game: game) }
    }

    private var help: String {
        job.flatMap { $0.showsProgress ? $0.progressText : nil } ?? game.folder.path
    }

    private var progress: Double? {
        job.flatMap { $0.showsProgress ? $0.progressFraction : nil }
    }

    /// The version and the game's badges: the title ID means little to a player, and the list and Get Info have it.
    private var subtitleLine: some View {
        HStack(spacing: 8) {
            if let version = game.version {
                let warning = library.versionWarning(for: game)
                Text("v\(version)")
                    .foregroundStyle(warning == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                    .lineLimit(1)
                    .fixedSize()
                    .help(warning?.help ?? "")
            }
            CardBadges(game: game)
                .frame(maxWidth: .infinity, alignment: .leading)
            // a fact about the game, at the end of its line
            if game.isSwitch2 {
                Text("Switch 2")
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(.red)
                    .help(GameBadges.switch2Help)
            }
        }
        // a line's height without a version or badges too, so every card's name sits as high
        .background(alignment: .leading) { Text(verbatim: " ").hidden() }
        .font(.callout)
    }
}

/// Under the name: the state, and the action at the end.
private struct GameStatus: View {
    let game: Game
    let job: Job?

    var body: some View {
        HStack(spacing: 8) {
            GameBadge(game: game, job: job)
            Spacer(minLength: 0)
            GameActionButton(game: game, job: job, compact: true)
        }
        .controlSize(.small)
    }
}

/// The game's state, or what its job is doing: the card's and the list's status.
struct GameBadge: View {
    let game: Game
    let job: Job?

    /// " · 64%", the whole build's, while one runs: the card's bar has no text of its own.
    private var percent: String {
        guard let job, job.status == .running, job.showsProgress, job.progress != nil else {
            return ""
        }
        return " · \(Int((job.progressFraction * 100).rounded()))%"
    }

    var body: some View {
        switch (job?.status, job?.kind) {
        case (.running?, .play?):
            Badge(
                text: job?.isBuilding == true
                    ? "Building\(percent)" : job?.isPreparing == true ? "Preparing…" : "Running",
                color: .green)
        case (.running?, .pack(let request)?):
            Badge(text: request.device == nil ? "Building IPA\(percent)" : "Installing\(percent)", color: .blue)
        case (.running?, .macApp?):
            Badge(text: "Making App\(percent)", color: .blue)
        case (.running?, .install?):
            Badge(text: "Installing\(percent)", color: .blue)
        case (.running?, _):
            // an extracted game's build only builds (Update All Builds, a play's rebuild first)
            Badge(
                text: game.isExtracted ? "Building\(percent)" : "Extracting\(percent)", color: .blue
            )
        case (.queued?, _):
            Badge(text: "Queued", color: .secondary)
        case (.failed?, _):
            Badge(text: "Failed", color: .red)
        default:
            if game.isCopying {
                Badge(text: "Copying…", color: .orange)
                    .help(
                        "Finder is still copying a game file here; NX Play waits until it's complete."
                    )
            } else {
                switch game.state {
                case .ready: Badge(text: "Ready", color: .green)
                case .extracted: Badge(text: "Extracted", color: .blue)
                case .notExtracted:
                    Badge(
                        text: game.hasPackages ? "Not extracted" : "No game files", color: .secondary
                    )
                }
            }
        }
    }
}

/// Play, Extract, or Stop / Cancel while its job runs.
struct GameActionButton: View {
    let game: Game
    let job: Job?
    /// The card's: Extract as its icon alone, beside the state that already says the game isn't extracted.
    var compact = false
    @Environment(Library.self) private var library

    var body: some View {
        if let job, job.status.isActive {
            let stops = job.kind == .play && !job.isBuilding
            // with an icon, so a tight card shows it alone instead of cutting the title short
            compactButton(
                stops ? (job.isQuitting ? "Force Stop" : "Stop") : "Cancel",
                systemImage: stops ? "stop.fill" : "xmark", role: .cancel
            ) {
                job.cancel()
            }
        } else if game.isExtracted {
            compactButton("Play", systemImage: "play.fill") { library.play(game) }
                .buttonStyle(.borderedProminent)
        } else {
            Group {
                if compact {
                    Button { library.extract(game) } label: {
                        IconLabel(title: "Extract", systemImage: "square.and.arrow.down")
                    }
                    .help("Extract")
                } else {
                    compactButton("Extract", systemImage: "square.and.arrow.down") { library.extract(game) }
                }
            }
            .disabled(!game.canExtract)
        }
    }

    /// Title and icon, or the icon alone when there's no room for the title.
    private func compactButton(
        _ title: LocalizedStringKey, systemImage: String, role: ButtonRole? = nil, action: @escaping () -> Void
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            Button(title, systemImage: systemImage, role: role, action: action)
                .labelStyle(.titleAndIcon)
            Button(role: role, action: action) { IconLabel(title: title, systemImage: systemImage) }
                .help(Text(title))
        }
    }
}

/// A button's icon alone, at the height its title gives it: a button that drops its title for want of room keeps its
/// height, beside a state pill and the cards around it.
private struct IconLabel: View {
    let title: LocalizedStringKey
    let systemImage: String

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: systemImage)
            Text(title).lineLimit(1).frame(width: 0).hidden()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
    }
}

/// A build's progress under the game's name, in the subtitle's place.
struct CardProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(Color.accentColor)
                    .frame(width: max(4, geometry.size.width * min(max(fraction, 0), 1)))
                    .animation(.easeOut(duration: 0.3), value: fraction)
            }
        }
        .frame(height: 6)
        // on the middle of the version's digits, not of the line's box, whose descender space sat it high
        .offset(y: 1)
        .accessibilityElement()
        .accessibilityLabel("Build progress")
        .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
    }
}
