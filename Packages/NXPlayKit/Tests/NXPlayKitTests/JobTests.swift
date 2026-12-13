import Foundation
import Testing

@testable import NXPlayKit

/// Job against stand-in scripts for nxplay.
@MainActor @Suite struct JobTests {
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(
            path: "nxplay-job-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    @Test func streamsOutputProgressAndTheExitCode() async throws {
        let job = try job(
            running: """
                echo "args: $*"
                echo '{"ev": "stage", "k": 2, "n": 4, "name": "shader split", "step": "reading", "t": 1793000000}'
                echo '{"ev": "progress", "k": 2, "name": "shader split", "step": "reading", "frac": 0.5, "eta": null, "t": 1793000000}'
                echo "Traceback (most recent call last):" >&2
                exit 3
                """, arguments: ["--build-only", "/games/A"])

        job.start()
        try await finished(job)

        #expect(job.status == .failed(3))
        #expect(job.log.lines.map(\.text).contains("args: --build-only /games/A"))
        #expect(job.progress?.stage == 2 && job.progress?.percent == 50)
        let shown = job.log.lines.map(\.text)
        #expect(shown.contains { $0.hasSuffix("[2/4] shader split · reading …") })
        #expect(!shown.contains { $0.hasPrefix("{") })  // events become lines, never raw JSON
        #expect(shown.contains("Traceback (most recent call last):"))
        #expect(job.log.lines.last?.text == "nxplay: failed (exit 3)")
        // NX Play's own lines are blue, as nxplay's are
        #expect(job.log.lines.last?.segments.first?.style.foreground == .standard(4))
        #expect(job.log.lines.first?.segments.first?.style.foreground == .standard(4))
    }

    /// The last line says how long the build took; a play only when it built, up to the game's start.
    @Test func theDoneLineSaysTheBuildsTime() async throws {
        let build = try job(running: "echo built")
        build.start()
        try await finished(build)
        #expect(build.log.lines.last?.text.hasPrefix("nxplay: done in ") == true)

        let ready = try job(running: "echo 'nxplay: starting the game'", kind: .play)
        ready.start()
        try await finished(ready)
        #expect(ready.log.lines.last?.text == "nxplay: done")

        let built = try job(
            running: """
                echo '{"ev": "stage", "k": 1, "n": 1, "name": "extract", "step": "", "t": 1793000000}'
                echo 'nxplay: starting the game'
                """, kind: .play)
        built.start()
        try await finished(built)
        #expect(built.log.lines.last?.text.hasPrefix("nxplay: done (built in ") == true)

        #expect(Job.duration(0.4) == "0s")
        #expect(Job.duration(45) == "45s")
        #expect(Job.duration(192) == "3m 12s")
        #expect(Job.duration(3723) == "1h 2m 3s")
        #expect(Job.duration(3600) == "1h 0m 0s")
    }

    @Test func cancelStopsTheWholeProcessTree() async throws {
        let pidFile = folder.appending(path: "child.pid")
        let job = try job(
            running: """
                sleep 60 &
                echo $! > '\(pidFile.path)'
                echo started
                wait
                """)

        job.stopGrace = 0.2
        job.start()
        try await until { job.log.lines.map(\.text).contains("started") }
        let child = try #require(
            Int32(
                String(contentsOf: pidFile, encoding: .utf8).trimmingCharacters(
                    in: .whitespacesAndNewlines)))
        job.cancel()
        try await finished(job)

        #expect(job.status == .cancelled)
        // the background child ignores SIGINT: the SIGTERM after it ends it
        try await until { kill(child, 0) != 0 }
    }

    @Test func aPlayIsPreparingUntilItBuildsOrTheGameStarts() async throws {
        let play = try job(
            running: """
                echo "nxnative: up to date"
                \(wait(for: "prepared"))
                echo "nxplay: starting the game"
                \(wait(for: "played"))
                """, kind: .play)
        play.start()
        try await until { play.note == "nxnative: up to date" }
        #expect(play.isPreparing && play.showsProgress)
        #expect(play.progressText == "nxnative: up to date")
        try signal("prepared")
        try await until { play.gameStarted }
        #expect(!play.isPreparing && !play.showsProgress)  // the game runs: no progress to show
        try signal("played")
        try await finished(play)

        // a build's first stage ends the preparing too
        let building = try job(
            running: """
                echo '{"ev": "stage", "k": 2, "n": 4, "name": "shader split", "step": "reading", "t": 1793000000}'
                echo '{"ev": "progress", "k": 2, "name": "shader split", "step": "reading", "frac": 0.5, "eta": null, "t": 1793000000}'
                \(wait(for: "built"))
                """, kind: .play)
        building.start()
        try await until { building.progress != nil }
        #expect(!building.isPreparing && building.isBuilding)
        try signal("built")
        try await finished(building)
    }

    /// NXPLAY_UPDATE=ask: nxplay's question shows on the job, and the answer reaches nxplay's stdin.
    @Test func aPlayAsksAndHearsTheAnswer() async throws {
        let job = try job(
            running: """
                echo '{"ev": "ask", "about": "update", "commits": 9, "game": [{"hash": "abc1234", "subject": "Fix the intro"}], "shaders": "recompile", "estimate": 600, "app": true}'
                read -r answer
                echo "answer: $answer"
                """, kind: .play)
        var asked = 0
        job.onAsk = { _ in asked += 1 }

        job.start()
        try await until { job.ask != nil }
        #expect(asked == 1)
        #expect(job.ask?.commits == 9 && job.ask?.shaders == .recompile)
        #expect(job.ask?.gameCommits.map(\.subject) == ["Fix the intro"])
        #expect(job.ask?.estimateText == "About 10 min, as last time (the Mac app included)")
        job.answer(.current)
        try await finished(job)

        #expect(job.ask == nil)
        #expect(job.status == .succeeded)
        #expect(job.log.lines.map(\.text).contains("answer: current"))
    }

    @Test func notPlayingEndsThePlayAsCancelled() async throws {
        let job = try job(
            running: """
                echo '{"ev": "ask", "about": "update", "commits": -1, "game": [], "shaders": "odd"}'
                read -r answer
                [[ "$answer" == cancel ]] && exit 0
                exit 1
                """, kind: .play)

        job.start()
        try await until { job.ask != nil }
        #expect(job.ask?.commits == nil && job.ask?.shaders == .unknown)
        #expect(job.ask?.headline == "New nxnative code, none of it for this game")
        job.answer(.cancel)
        try await finished(job)
        #expect(job.status == .cancelled)
    }

    private func job(running body: String, arguments: [String] = [], kind: Job.Kind = .extract)
        throws -> Job
    {
        let script = folder.appending(path: "nxplay")
        try ("#!/bin/bash\n" + body + "\n").write(to: script, atomically: true, encoding: .utf8)
        let game = Game(
            folder: folder, name: "Test", titleID: nil, version: nil, languages: [], iconURL: nil,
            buildFolder: nil, ipaURL: nil, xcodeBuildFolder: nil, hasPackages: true,
            state: .notExtracted)
        return Job(
            kind: kind, game: game,
            command: NXPlayCommand(
                script: script, arguments: arguments,
                environment: ProcessInfo.processInfo.environment))
    }

    /// A script line that holds until the test calls `signal`, so a state can be checked before the script moves on,
    /// however slow the machine. It gives up after 30 s so a failed test leaves no script behind.
    private func wait(for name: String) -> String {
        "for _ in {1..600}; do [ -e '\(folder.appending(path: name).path)' ] && break; sleep 0.05; done"
    }

    private func signal(_ name: String) throws {
        try Data().write(to: folder.appending(path: name))
    }

    private func finished(_ job: Job) async throws {
        try await until { !job.status.isActive }
    }

    private func until(timeout: Duration = .seconds(15), _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            guard ContinuousClock.now < deadline else { throw CancellationError() }
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
