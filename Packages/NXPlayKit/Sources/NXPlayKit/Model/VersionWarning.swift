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
        return "nxnative's profile for this game was brought up on \(versions), not this version\(this): the build "
            + "has the profile's settings and this version's own shaders, but the game may not run as well. With "
            + "the \(verified.last ?? versions) update in the game's folder, the next build uses it."
    }
}
