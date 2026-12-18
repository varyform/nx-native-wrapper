import Foundation
import Testing

@testable import NXPlayKit

struct JobStopTests {
    /// Stop finds a game's host by name in the play's process group, which Process gives the child of its own.
    @Test func findsAProcessOfTheGroupByName() throws {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sleep")
        process.arguments = ["10"]
        try process.run()
        defer { process.terminate() }
        let pid = process.processIdentifier

        #expect(Job.processName(pid) == "sleep")
        #expect(Job.processes(inGroup: pid, named: "sleep") == [pid])
        #expect(Job.processes(inGroup: pid, named: "dmhost").isEmpty)
        #expect(Job.processes(inGroup: getpgrp(), named: "sleep").isEmpty)
    }

    /// Nothing plays: NX Play quits at once, as before.
    @MainActor @Test func quitsAtOnceWithNoGameToAsk() {
        let suite = testDefaultsName()
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        let library = Library(defaults: UserDefaults(suiteName: suite)!, isScreenshot: true)
        #expect(library.quitGamesFirst() == .terminateNow)
    }
}
