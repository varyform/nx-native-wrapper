import Foundation

extension Job {
    /// " in 3m 12s": the build's time. A play's time stops when the game takes over, and one that didn't build
    /// first (the game was ready) has none to say.
    var took: String {
        guard let startedAt, let end = gameStartedAt ?? finishedAt else { return "" }
        let time = Self.duration(end.timeIntervalSince(startedAt))
        guard kind == .play else { return " in " + time }
        return progress == nil ? "" : " (built in \(time))"
    }

    /// "45s", "3m 12s", "1h 2m 3s"
    nonisolated static func duration(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded()))
        let parts = [(s / 3600, "h"), (s / 60 % 60, "m"), (s % 60, "s")]
        let shown = parts.drop { $0.0 == 0 }.map { "\($0.0)\($0.1)" }
        return shown.isEmpty ? "0s" : shown.joined(separator: " ")
    }
}
