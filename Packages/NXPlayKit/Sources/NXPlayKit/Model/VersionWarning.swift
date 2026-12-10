import Foundation

/// A build of a game version nxnative's profile wasn't brought up on. build_ipa_from_nsp.py's report_profile_status
/// says it in red: "[RED] this Mac build uses v65536 (1.1), which game profile 01007960049A0000 was not brought up on
/// (v131072 1.2): its settings, with this version's own shaders; …". The build works, but the fixes made for the
/// verified version may miss this one, so the game's version shows in red until a build without the warning.
public struct VersionWarning: Codable, Equatable, Sendable {
    /// The game's version when the build said it (Game.version): a folder that gets another version shows it plain.
    public let version: String?
    /// The versions the profile was brought up on, as the game shows them: ["1.2"].
    public let verified: [String]
    /// What nxnative said, without its "[RED] ".
    public let message: String

    static let marker = "was not brought up on ("

    /// nxnative's line, from a say's text, or nil for any other line.
    static func message(in line: String) -> String? {
        guard let red = line.range(of: "[RED] "), line.contains(marker) else { return nil }
        return String(line[red.upperBound...])
    }

    init(message: String, version: String?) {
        self.message = message
        self.version = version
        // "(v131072 1.2, v196608 1.3)": each build's number, then the version players know
        let list = message.range(of: Self.marker).map { message[$0.upperBound...] }
        let builds = list.map { $0.prefix { $0 != ")" } }.map(String.init) ?? ""
        verified = builds.components(separatedBy: ", ").compactMap { build in
            let shown = build.split(separator: " ", maxSplits: 1).last.map(String.init) ?? ""
            return shown.isEmpty ? nil : shown
        }
    }

    /// For the version's tooltip.
    public var help: String {
        let this = version.map { " \($0)" } ?? ""
        guard !verified.isEmpty else {
            return "nxnative's profile wasn't brought up on this version\(this): the game may not run as well."
        }
        let versions = verified.joined(separator: ", ")
        let said =
            "nxnative's profile for this game was brought up on \(versions), not this version\(this): the build has "
            + "the profile's settings and this version's own shaders, but the game may not run as well."
        // an update helps only a copy older than the profile; a newer one waits for nxnative to catch up
        switch relation {
        case .older:
            let newest = verified.max(by: Self.isOlder) ?? versions
            return said + " With the \(newest) update in the game's folder, the next build uses it."
        case .newer:
            return said + " This version is newer than any nxnative verified: a later nxnative may add it."
        case nil:
            return said
        }
    }

    enum Relation { case older, newer }

    /// Whether this version is older than every version the profile was brought up on, or newer than all of them; nil
    /// between them or unknown.
    var relation: Relation? {
        guard let version, !verified.isEmpty else { return nil }
        if verified.allSatisfy({ Self.isOlder(version, $0) }) { return .older }
        if verified.allSatisfy({ Self.isOlder($0, version) }) { return .newer }
        return nil
    }

    /// "1.0.3" before "1.0.10": numbers compared as numbers.
    static func isOlder(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: .numeric) == .orderedAscending
    }
}
