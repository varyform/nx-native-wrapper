import Foundation

/// The log's Builds list: what runs, what waits and in which order, and what finished since NX Play opened. Each
/// game has one job at a time (its last), so a game is in the list once; picking a row selects the game, and the
/// log beside the list shows that job's output.
extension Library {
    public struct BuildRows {
        public var running: [Job] = []
        /// This Mac's, in the order they start: the ones the player can reorder.
        public var waiting: [Job] = []
        /// Another Mac's builds of games in a folder both have, waiting there.
        public var waitingElsewhere: [Job] = []
        public var finished: [Job] = []

        public var isEmpty: Bool {
            running.isEmpty && waiting.isEmpty && waitingElsewhere.isEmpty && finished.isEmpty
        }
    }

    public var buildRows: BuildRows {
        var rows = BuildRows()
        rows.running = buildingJobs.filter { $0.status == .running }
        rows.waiting = waitingHere
        rows.waitingElsewhere = sharedJobs.values.filter { $0.status == .queued }
            .sorted { $0.game.name < $1.game.name }
        rows.finished = jobs.values
            .filter { Self.isFinishedBuild($0) && !clearedBuilds.contains($0.id) }
            .sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }
        return rows
    }

    /// A build that ended, or a play that ended before its game started (its build failed or was cancelled); not a
    /// game that was played.
    static func isFinishedBuild(_ job: Job) -> Bool {
        guard !job.status.isActive else { return false }
        return job.kind != .play || (!job.gameStarted && job.status != .succeeded)
    }

    /// The waiting builds of this Mac, in the order they start: only these can be moved (another Mac's are its own).
    public var waitingHere: [Job] { queue.filter { $0.status == .queued } }

    /// Drag and drop in the list: offsets in `waitingHere`.
    public func moveWaiting(fromOffsets source: IndexSet, toOffset destination: Int) {
        var waiting = waitingHere
        waiting.move(fromOffsets: source, toOffset: destination)
        queue = waiting
    }

    /// Next to start once the running build ends.
    public func moveToFront(_ job: Job) {
        guard let index = waitingHere.firstIndex(where: { $0 === job }), index > 0 else { return }
        moveWaiting(fromOffsets: [index], toOffset: 0)
    }

    public func canMoveToFront(_ job: Job) -> Bool {
        waitingHere.firstIndex { $0 === job }.map { $0 > 0 } ?? false
    }

    /// Cancel Waiting: the running build goes on, and nothing starts after it. They leave the list rather than fill it
    /// with a cancelled row for each game (Extract All and Update All Builds queue a whole library).
    public func cancelWaiting() {
        let waiting = waitingHere
        guard !waiting.isEmpty else { return }
        queue = []
        activity.record(.you, "Cancel Waiting", detail: Self.count(waiting.count, "build"))
        clearedBuilds.formUnion(waiting.map(\.id))
        for job in waiting {
            // once for them all, below: finished(_:) reads the games folders again for each
            job.onFinish = nil
            job.cancel()
            logEnd(of: job)
        }
        startNextExtraction()  // with none left, no longer waiting for the power adapter
        quitIfIdle()
    }

    /// Clear: the finished rows leave the list; each game keeps its log.
    public func clearFinishedBuilds() {
        clearedBuilds.formUnion(buildRows.finished.map(\.id))
    }
}
