import Foundation
import Testing

@testable import NXPlayKit

/// A class, so each test's settings domain is removed when it ends.
@MainActor @Suite final class VersionWarningTests {
    private var suites: [String] = []

    deinit {
        suites.forEach(removeTestDefaults)
    }

    private func defaults() -> UserDefaults {
        let suite = testDefaultsName()
        suites.append(suite)
        return UserDefaults(suiteName: suite)!
    }

    // build_ipa_from_nsp.py's report_profile_status, for Bayonetta 2 1.1 beside a profile brought up on 1.2
    static let said =
        "[06:48:34] [RED] this Mac build uses v65536 (1.1), which game profile 01007960049A0000 was not brought up on "
        + "(v131072 1.2): its settings, with this version's own shaders; every module is a registered build"
    static let stage = #"{"ev": "stage", "k": 1, "n": 6, "name": "extract", "t": 1765000000}"#

    static func say(_ message: String) -> String {
        // as the script writes it: "ev" first
        let text = String(decoding: try! JSONEncoder().encode(message), as: UTF8.self)
        return #"{"ev": "say", "msg": \#(text), "t": 1765000000}"#
    }

    private func game(_ version: String?) -> Game {
        Game(
            folder: URL(filePath: "/games/Bayonetta 2 OLD"), name: "Bayonetta 2", titleID: "01007960049A0000",
            version: version, languages: [], iconURL: nil, buildFolder: nil, ipaURL: nil, xcodeBuildFolder: nil,
            hasPackages: true, state: .ready)
    }

    private func job(_ lines: [String], _ status: Job.Status, version: String? = "1.1") -> Job {
        let job = Job(
            kind: .rebuild, game: game(version),
            command: NXPlayCommand(script: URL(filePath: "/usr/bin/true"), arguments: [], environment: [:]))
        job.showScreenshot(lines, status: status)
        return job
    }

    @Test func readsTheVersionsTheProfileWasBroughtUpOn() {
        let message = VersionWarning.message(in: Self.said)
        #expect(message?.hasPrefix("this Mac build uses v65536 (1.1)") == true)
        #expect(VersionWarning.message(in: "[RED] 3 file(s) could not be read") == nil)
        #expect(VersionWarning.message(in: "this Mac build uses the registered v131072 (1.2) builds") == nil)

        let warning = VersionWarning(message: message!, version: "1.1")
        #expect(warning.verified == ["1.2"])
        #expect(warning.help.contains("brought up on 1.2, not this version 1.1"))

        let several = VersionWarning(
            message: "this IPA uses v0 (1.0.0), which game profile X was not brought up on (v65536 1.0.1, v131072 "
                + "1.0.2): its settings", version: "1.0.0")
        #expect(several.verified == ["1.0.1", "1.0.2"])
        #expect(several.help.contains("With the 1.0.2 update"))

        // a copy newer than the profile: no update to get, nxnative has to catch up
        let newer = VersionWarning(
            message: "this Mac build uses v196608 (1.0.3), which game profile X was not brought up on (v0 1.0.0): "
                + "its settings", version: "1.0.3")
        #expect(newer.relation == .newer)
        #expect(!newer.help.contains("update in the game's folder"))
        #expect(newer.help.contains("newer than any nxnative verified"))
        #expect(VersionWarning(message: several.message, version: "1.0.10").relation == .newer)  // numbers, not text
        #expect(VersionWarning(message: several.message, version: nil).relation == nil)
    }

    @Test func theReaderNotesTheWarningAndThatTheScriptRan() {
        var reader = BuildOutputReader()
        #expect(reader.read(Self.say("first line\n" + Self.said)).count == 2)  // shown as it is
        #expect(reader.versionWarning?.hasPrefix("this Mac build uses") == true)
        #expect(!reader.built)
        _ = reader.read(Self.stage)
        #expect(reader.built)
    }

    @Test func aBuildKeepsItUntilOneWithoutIt() {
        let defaults = defaults()
        let library = Library(defaults: defaults, isScreenshot: true)
        library.finished(job([Self.stage, Self.say(Self.said)], .succeeded))
        #expect(library.versionWarning(for: game("1.1"))?.verified == ["1.2"])
        #expect(library.versionWarning(for: game("1.2")) == nil)  // another version in the folder: plain

        // remembered; a play that only started the game, or a failed build, doesn't take it away
        let next = Library(defaults: defaults, isScreenshot: true)
        #expect(next.versionWarning(for: game("1.1")) != nil)
        next.finished(job(["nxplay: starting the game"], .succeeded))
        next.finished(job([Self.stage], .failed(1)))
        #expect(next.versionWarning(for: game("1.1")) != nil)

        next.finished(job([Self.stage, Self.say("this Mac build uses the registered builds")], .succeeded))
        #expect(next.versionWarning(for: game("1.1")) == nil)
        #expect(Library(defaults: defaults, isScreenshot: true).versionWarnings.isEmpty)
    }
}
