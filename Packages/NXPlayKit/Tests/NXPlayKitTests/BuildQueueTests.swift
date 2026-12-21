import Foundation
import Testing

@testable import NXPlayKit

/// The log's Builds list: the running build, the queue in its turn, and the finished builds.
@MainActor @Suite final class BuildQueueTests {
    private var suites: [String] = []

    deinit { suites.forEach(removeTestDefaults) }

    private func library() -> Library {
        let suite = testDefaultsName()
        suites.append(suite)
        return Library(defaults: UserDefaults(suiteName: suite)!, isScreenshot: true)
    }

    /// A job in the given state, without a process; a waiting one joins the queue as `run` does.
    private func job(
        _ name: String, _ kind: Job.Kind, _ status: Job.Status, in library: Library, gameStarted: Bool = false
    ) -> Job {
        let game = Game(
            folder: URL(filePath: "/games/\(name)"), name: name, titleID: nil, version: nil,
            languages: [], iconURL: nil, buildFolder: nil, ipaURL: nil, xcodeBuildFolder: nil,
            hasPackages: true, state: .ready)
        let job = Job(
            kind: kind, game: game,
            command: NXPlayCommand(script: URL(filePath: "/usr/bin/true"), arguments: [], environment: [:]))
        job.showScreenshot([], status: status)
        job.gameStarted = gameStarted
        library.jobs[game.id] = job
        if status == .queued { library.queue.append(job) }
        return job
    }

    @Test func theQueueIsListedInItsTurnAndCanBeReordered() {
        let library = library()
        let running = job("Running", .rebuild, .running, in: library)
        // names out of order: the turn decides, not the name
        _ = job("C", .extract, .queued, in: library)
        let a = job("A", .rebuild, .queued, in: library)
        let b = job("B", .macApp, .queued, in: library)
        #expect(library.buildRows.running.map(\.id) == [running.id])
        #expect(library.buildRows.waiting.map(\.game.name) == ["C", "A", "B"])
        #expect(library.buildingJobs.map(\.game.name) == ["Running", "C", "A", "B"])

        library.moveToFront(b)
        #expect(library.waitingHere.map(\.game.name) == ["B", "C", "A"])
        #expect(!library.canMoveToFront(b) && library.canMoveToFront(a))
        library.moveWaiting(fromOffsets: [0], toOffset: 3)
        #expect(library.waitingHere.map(\.game.name) == ["C", "A", "B"])

        // a waiting build removed from the queue is no longer waiting, and the rest keep their turn
        a.cancel()
        #expect(library.waitingHere.map(\.game.name) == ["C", "B"])
        #expect(library.buildRows.finished.map(\.game.name) == ["A"])
    }

    @Test func cancelWaitingEmptiesTheQueueAndLeavesTheRunningBuild() {
        let library = library()
        let running = job("Running", .rebuild, .running, in: library)
        let done = job("Done", .extract, .succeeded, in: library)
        let waiting = ["A", "B", "C"].map { job($0, .extract, .queued, in: library) }
        library.cancelWaiting()
        #expect(waiting.allSatisfy { $0.status == .cancelled })
        #expect(running.status == .running && library.queue.isEmpty)
        #expect(library.buildRows.waiting.isEmpty)
        #expect(library.buildRows.finished.map(\.id) == [done.id])  // no row for each of them
        #expect(!library.isBusy(waiting[0].game))
    }

    @Test func cancelWaitingOnBatteryStartsNothing() {
        let library = library()
        library.isOnBattery = { true }
        library.buildsWaitForPower = true
        let waiting = ["A", "B"].map { job($0, .extract, .queued, in: library) }
        library.startNextExtraction()
        #expect(library.waitingForPower)
        library.cancelWaiting()
        #expect(waiting.allSatisfy { $0.status == .cancelled })
        #expect(!library.waitingForPower && !library.buildsWaitForPower && library.powerTimer == nil)
    }

    @Test func finishedBuildsAreListedUntilCleared() {
        let library = library()
        let failed = job("Failed", .rebuild, .failed(1), in: library)
        let done = job("Done", .extract, .succeeded, in: library)
        done.finishedAt = failed.finishedAt.map { $0.addingTimeInterval(60) }
        // a game that was played isn't a build; a play whose build failed before the game started is
        _ = job("Played", .play, .succeeded, in: library, gameStarted: true)
        _ = job("Broken", .play, .failed(1), in: library)
        #expect(library.buildRows.finished.map(\.game.name).first == "Done")
        #expect(Set(library.buildRows.finished.map(\.game.name)) == ["Done", "Failed", "Broken"])

        library.clearFinishedBuilds()
        #expect(library.buildRows.isEmpty)
        // each game keeps its log
        #expect(library.job(for: failed.game) === failed)
    }
}
