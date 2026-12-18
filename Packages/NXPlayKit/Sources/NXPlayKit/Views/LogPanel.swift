import SwiftUI

/// The selected game's last nxplay run: what it is doing and its whole output, with the Builds list on its left
/// while there are builds to list.
struct LogPanel: View {
    @Environment(Library.self) private var library

    /// The log's header and the Builds list's, one height so their dividers line up.
    static let headerHeight = 34.0

    var body: some View {
        HStack(spacing: 0) {
            if !library.buildRows.isEmpty {
                BuildQueueList().frame(width: 240)
                Divider()
            }
            output
        }
    }

    private var output: some View {
        let game = library.selectedGame
        let job = game.flatMap(library.job(for:))
        return VStack(spacing: 0) {
            // the header keeps its height; the split view's extra height goes to the output
            header(game: game, job: job)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            if let job, let report = library.failures[job.id] {
                FailureCard(job: job, report: report)
                    .fixedSize(horizontal: false, vertical: true)
                Divider()
            }
            Group {
                if let job {
                    LogTextView(jobID: job.id, log: job.log)
                } else {
                    ContentUnavailableView(
                        "No Output",
                        systemImage: "text.alignleft",
                        description: Text(
                            game == nil
                                ? "Select a game."
                                : "Extract or play the game to see nxplay's output here.")
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func header(game: Game?, job: Job?) -> some View {
        HStack(spacing: 10) {
            Text(game?.name ?? "Log").font(.headline).lineLimit(1)
            if let job {
                Text(statusText(job))
                    .foregroundStyle(job.status == .succeeded && !job.warnings.isEmpty ? .orange : .secondary)
                    .lineLimit(1)
                    .help(warningHelp(job))
                if job.status == .running, job.kind != .play || job.isBuilding,
                    let progress = job.progress
                {
                    ProgressView(value: progress.fraction)
                        .frame(width: 140)
                    Text(progress.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let job, job.status.isActive {
                Button(
                    job.kind == .play && !job.isBuilding ? (job.isQuitting ? "Force Stop" : "Stop") : "Cancel"
                ) { job.cancel() }
            }
            if let job {
                Button("Copy", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(job.log.text, forType: .string)
                }
                .labelStyle(.iconOnly)
                .help("Copy the output")
            }
            if let logs = game?.logsFolder {
                Button("Build Logs", systemImage: "folder") { NSWorkspace.shared.open(logs) }
                    .labelStyle(.iconOnly)
                    .help("Open the build's per-step logs")
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .frame(height: Self.headerHeight)
    }

    private func statusText(_ job: Job) -> String {
        let action = job.kind.actionTitle
        let state =
            switch job.status {
            case .queued: "waiting"
            case .running: job.kind == .play && !job.isBuilding ? "running" : "in progress"
            case .succeeded where !job.warnings.isEmpty: "done, with a warning"
            case .succeeded: "done"
            case .failed(let code): "failed (exit \(code))"
            case .cancelled: "cancelled"
            }
        return "\(action) · \(state)"
    }

    private func warningHelp(_ job: Job) -> String {
        guard job.status == .succeeded, !job.warnings.isEmpty else { return "" }
        return "Finished without what \(job.warnings.joined(separator: ", ")) makes: the log says why."
    }
}
