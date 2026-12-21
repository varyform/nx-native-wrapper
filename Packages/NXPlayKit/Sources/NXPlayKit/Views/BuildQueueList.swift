import SwiftUI

/// The log's Builds list, on its left while there's any: the running build, the ones waiting (drag to change their
/// turn), and the ones that finished, latest first. Picking a row selects its game, so the log beside it shows that
/// build's output; the grid or list selects the same game.
struct BuildQueueList: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        let rows = library.buildRows
        VStack(spacing: 0) {
            HStack {
                Text("Builds").font(.headline)
                Spacer()
                if !rows.finished.isEmpty {
                    Button("Clear") { library.clearFinishedBuilds() }
                        .help("Take the finished builds off the list; their logs stay with their games")
                }
            }
            .controlSize(.small)
            .padding(.horizontal, 12)
            .frame(height: LogPanel.headerHeight)
            Divider()
            List(selection: $library.selection) {
                ForEach(rows.running) { BuildRow(job: $0).tag($0.game.id) }
                ForEach(Array(rows.waiting.enumerated()), id: \.element.id) { turn, job in
                    BuildRow(job: job, turn: turn).tag(job.game.id)
                }
                .onMove { library.moveWaiting(fromOffsets: $0, toOffset: $1) }
                ForEach(rows.waitingElsewhere) { BuildRow(job: $0).tag($0.game.id) }
                ForEach(rows.finished) { BuildRow(job: $0).tag($0.game.id) }
            }
            .listStyle(.plain)
            // below the list, not in it: in reach however long the queue is
            if !rows.waiting.isEmpty {
                Divider()
                Button("Cancel Waiting (\(rows.waiting.count))", systemImage: "xmark") { library.cancelWaiting() }
                    .help("Take every waiting build off the queue; the one running goes on")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
        }
    }
}

/// A build in the list: the game, what it's doing, and how it ended.
private struct BuildRow: View {
    let job: Job
    /// Its place among this Mac's waiting builds, 0 the next to start.
    var turn: Int?
    @Environment(Library.self) private var library

    var body: some View {
        HStack(spacing: 8) {
            GameIcon(url: library.icon(for: job.game)).frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(job.game.name).lineLimit(1).truncationMode(.middle)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                // always laid out, hidden when idle: a row whose height changed while the list moved it (a build
                // ending goes from running to finished and loses its bar) crashed AppKit's table in endUpdates
                ProgressView(value: job.progressFraction).controlSize(.mini)
                    .opacity(job.status == .running && !job.isPreparing ? 1 : 0)
                    .accessibilityHidden(job.status != .running || job.isPreparing)
            }
            Spacer(minLength: 0)
            mark
        }
        .padding(.vertical, 2)
        .help(job.status.isActive ? job.progressText : subtitle)
        .contextMenu {
            if library.canMoveToFront(job) {
                Button("Build Next") { library.moveToFront(job) }
            }
            if job.status.isActive {
                Button(job.status == .queued ? "Remove from Queue" : "Cancel Build") { job.cancel() }
            }
        }
    }

    private var subtitle: String {
        let action = job.kind.actionTitle
        switch job.status {
        case .running: return job.progressText
        case .queued where turn == 0:
            return action + (library.waitingForPower ? " · waiting for the power adapter" : " · next")
        case .queued: return turn == nil ? job.progressText : action + " · waiting"
        default: break
        }
        let state =
            switch job.status {
            case .succeeded where !job.warnings.isEmpty: "done, with a warning"
            case .succeeded: "done"
            case .failed(let code): "failed (exit \(code))"
            default: "cancelled"
            }
        let time = job.finishedAt.map { " · " + $0.formatted(date: .omitted, time: .shortened) } ?? ""
        return "\(action) · \(state)\(time)"
    }

    @ViewBuilder private var mark: some View {
        switch job.status {
        case .running: EmptyView()
        case .queued: Image(systemName: "clock").foregroundStyle(.secondary)
        case .succeeded where !job.warnings.isEmpty:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        case .succeeded: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        case .cancelled: Image(systemName: "minus.circle").foregroundStyle(.secondary)
        }
    }
}

extension Job.Kind {
    /// What the job does, as its log and the Builds list name it.
    var actionTitle: String {
        switch self {
        case .extract: "Extract"
        case .rebuild: "Rebuild"
        case .play: "Play"
        case .pack(let request): request.title
        case .macApp: "Make Mac App"
        case .install(let device): "Install on \(device.name)"
        case .moveBuild: "Move Build"
        }
    }
}
