import Foundation
import Testing

@testable import NXPlayKit

/// NX Play's own log: its entries, their file, and what the library writes in it.
@MainActor @Suite final class ActivityLogTests {
    private let folder = FileManager.default.temporaryDirectory.appending(
        path: "nxplay-activity-\(UUID().uuidString)", directoryHint: .isDirectory)
    private var file: URL { folder.appending(path: "Logs/Activity.log") }
    private var suites: [String] = []

    deinit {
        try? FileManager.default.removeItem(at: folder)
        suites.forEach(removeTestDefaults)
    }

    private func library() -> Library {
        let suite = testDefaultsName()
        suites.append(suite)
        return Library(defaults: UserDefaults(suiteName: suite)!, isScreenshot: true)
    }

    private func job(_ script: String, kind: Job.Kind = .rebuild) throws -> Job {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "script.sh")
        try Data(script.utf8).write(to: file)
        let game = Game(
            folder: folder.appending(path: "Celeste"), name: "Celeste", titleID: nil, version: nil, languages: [],
            iconURL: nil, buildFolder: nil, ipaURL: nil, xcodeBuildFolder: nil, hasPackages: true, state: .ready)
        return Job(kind: kind, game: game, command: NXPlayCommand(script: file, arguments: [], environment: [:]))
    }

    @Test func theFileGivesBackWhatWasLogged() async throws {
        let log = ActivityLog(file: file)
        // before the file was read: written after what's in it
        let play = log.begin(.you, "Play", subject: "Celeste")
        await log.load()
        let build = log.wait(.remote, "Rebuild", subject: "Ori", detail: "asked by Mini")
        log.start(build)
        log.end(build, .failed, detail: "exit 1")
        log.end(play, detail: "played 3m")
        log.end(play, .failed)  // it ended already
        log.record(.background, "Back Up Save", subject: "Celeste", since: .now.addingTimeInterval(-90))
        log.record(.you, "Extract All", detail: "3 games")

        let next = ActivityLog(file: file)
        await next.load()
        #expect(next.entries.map(\.title) == ["Play", "Rebuild", "Back Up Save", "Extract All"])
        #expect(next.entries.map(\.state) == [.done, .failed, .done, .done])
        #expect(next.entries.map(\.source) == [.you, .remote, .background, .you])
        #expect(next.entries[0].detail == "played 3m" && next.entries[0].duration != nil)
        #expect(next.entries[1].detail == "asked by Mini · exit 1")
        #expect(next.entries[2].durationText == "1m 30s")
        #expect(next.entries[3].duration == nil)  // a moment, not work
    }

    @Test func whatNeverEndedWasInterrupted() async {
        let log = ActivityLog(file: file)
        await log.load()
        _ = log.begin(.you, "Rebuild", subject: "Ori")
        // no quit: a crash
        let next = ActivityLog(file: file)
        await next.load()
        #expect(next.entries.map(\.state) == [.interrupted])

        _ = next.begin(.you, "Play", subject: "Ori")
        next.quit()
        #expect(next.entries.map(\.state) == [.interrupted, .interrupted, .done])
        #expect(next.entries[1].duration != nil && next.entries[2].title == "Quit NX Play")
    }

    @Test func aLogGrownLongIsCutToItsLatest() throws {
        let lines = (0..<30).flatMap { n in
            ["started", "done"].map { "2026-12-21T10:00:0\(n % 10).000Z\tid\(n)\tyou\t\($0)\t\t\(n)\t\t" }
        }
        ActivityLog.append(lines + ["not a line of the log"], to: file)
        #expect(ActivityLog.read(file, limit: 28).count == 28)  // not far past it: the file stays
        #expect(try String(contentsOf: file, encoding: .utf8).contains("\tid0\t"))
        #expect(ActivityLog.read(file, limit: 10).map(\.title) == (20..<30).map(String.init))
        let left = try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
        #expect(left.count == 20 && left[0].contains("\tid20\t"))
    }

    @Test func aDetailIsOneLineWithoutARemotesPassword() {
        let log = ActivityLog()
        log.record(
            .background, "Back Up Save",
            detail: "push failed:\tfatal: unable to access 'https://me:secret@example.com/saves.git/'\n")
        #expect(log.entries[0].detail == "push failed: fatal: unable to access 'https://example.com/saves.git/'")
    }

    @Test func aSettingIsLoggedOnceItStaysPut() {
        let log = ActivityLog()
        for (from, to) in [("", "/a"), ("/a", "/ab"), ("/ab", "/abc")] {
            log.settingChanged("Build folder", from: from, to: to)
        }
        log.settingChanged("Players", from: "each", to: "merged")
        log.settingChanged("Players", from: "merged", to: "each")  // back where it was
        #expect(log.entries.isEmpty)
        log.settleChanges()
        #expect(log.entries.map(\.detail) == ["Build folder: not set → /abc"])
    }

    @Test func aBuildIsFollowedFromTheQueueToItsEnd() async throws {
        let library = library()
        let job = try job("exit 3")
        library.track(job, askedBy: nil)
        #expect(library.activity.entries.last?.state == .waiting)
        await withCheckedContinuation { ended in
            job.onFinish = { job in
                library.logEnd(of: job)
                ended.resume()
            }
            job.start()
            #expect(library.activity.entries.last?.state == .running)
        }
        let entry = try #require(library.activity.entries.last)
        #expect(entry.title == "Rebuild" && entry.subject == "Celeste" && entry.source == .you)
        #expect(entry.state == .failed && entry.detail == "exit 3" && entry.duration != nil)
    }

    @Test func theEndSaysHowLongItWaitedAndPlayed() async throws {
        let job = try job("echo 'nxplay: starting the game'", kind: .play)
        await withCheckedContinuation { ended in
            job.onFinish = { _ in ended.resume() }
            job.start()
        }
        let started = try #require(job.startedAt)
        let (state, detail) = Library.outcome(of: job, asked: started.addingTimeInterval(-60), failure: nil)
        #expect(state == .done && detail.hasPrefix("waited 1m 0s · played "))
    }

    @Test func cancelWaitingLogsTheBuildsItCancels() throws {
        let library = library()
        let job = try job("")
        library.track(job, askedBy: nil)
        library.jobs[job.game.id] = job
        library.queue = [job]
        library.cancelWaiting()
        #expect(library.activity.entries.suffix(2).map(\.title) == ["Rebuild", "Cancel Waiting"])
        #expect(library.activity.entries.suffix(2).map(\.state) == [.cancelled, .done])
    }

    @Test func theWindowListsTheLatestFirstByDay() {
        let log = ActivityLog()
        let now = Date.now
        log.record(.you, "Extract All")
        log.record(.background, "Mac Asleep", since: now.addingTimeInterval(-2 * 86_400))
        log.record(.background, "Back Up Save", subject: "Pokémon")
        let all = ActivityView.shown(log.entries, source: nil, search: "")
        #expect(all.map(\.title) == ["Back Up Save", "Extract All", "Mac Asleep"])
        #expect(ActivityView.days(all).count == 2)
        #expect(ActivityView.shown(log.entries, source: .you, search: "").map(\.title) == ["Extract All"])
        #expect(ActivityView.shown(log.entries, source: nil, search: "pokemon back").count == 1)
        // copied as the file has it: the oldest first
        #expect(ActivityView.text([], of: all).split(separator: "\n").first?.contains("Mac Asleep") == true)
        #expect(ActivityView.text([all[1].id], of: all).contains("You  Extract All  Done"))
    }

    @Test func theScreenshotShowsEveryKindOfEntry() {
        let now = Date.now
        let entries = Screenshots.activity(games: [], version: "2.0.0", now: now)
        #expect(Set(entries.map(\.source)) == Set(ActivityLog.Source.allCases))
        #expect(
            Set(entries.map(\.state))
                == [.waiting, .running, .done, .warning, .failed, .cancelled, .interrupted])
        #expect(Set(entries.map(\.id)).count == entries.count)
        #expect(entries.allSatisfy { $0.asked < now && ($0.ended ?? now) <= now })
    }

    @Test(arguments: [
        ("save backup: committed 2 files in x, pushed", ActivityLog.State.done),
        ("save backup: committed 2 files in x, not pushed: the repository has no remote", .warning),
        ("save backup: committed 1 file in x, push failed: no network", .warning),
        ("save backup: commit failed: x", .failed),
    ])
    func aBackupThatStayedHereIsAWarning(note: String, state: ActivityLog.State) {
        #expect(SaveBackup.state(of: note) == state)
    }
}
