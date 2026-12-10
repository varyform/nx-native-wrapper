import Foundation

/// The version shown in red on a game's card and in the list while its build packs a version nxnative's profile
/// wasn't brought up on (VersionWarning).
extension Library {
    /// The warning for the game's version now: a folder that got another version since shows it plain until it's
    /// built.
    public func versionWarning(for game: Game) -> VersionWarning? {
        guard let warning = versionWarnings[game.id], warning.version == game.version else { return nil }
        return warning
    }

    /// Kept from a build that said it, dropped by one that ran without it. A play that only started the game says
    /// nothing either way.
    func noteVersionWarning(of job: Job) {
        if let message = job.versionWarning {
            // a first build reads the version from what it extracted: the game as the refresh after it found it
            let version = games.first { $0.id == job.game.id }?.version ?? job.game.version
            let warning = VersionWarning(message: message, version: version)
            if versionWarnings[job.game.id] != warning { versionWarnings[job.game.id] = warning }
        } else if job.built, job.status == .succeeded, versionWarnings[job.game.id] != nil {
            versionWarnings[job.game.id] = nil
        }
    }
}
