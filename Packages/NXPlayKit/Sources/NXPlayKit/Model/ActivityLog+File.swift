import Foundation

/// The log on disk: a line when something starts and another when it ends, so a crash still shows what ran. Fields
/// are separated by tabs: when the line was written, an id both lines share, who asked, the state, the seconds it took,
/// what, the game, and details. Text rather than a database: Console and a bug report can show it as it is.
extension ActivityLog {
    /// Made by hand rather than from the bundle's name: Uninstall removes the same folder.
    nonisolated static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(
            path: "Library/Logs/NX Play", directoryHint: .isDirectory)
    }

    nonisolated static var standardFile: URL { folder.appending(path: "Activity.log") }

    /// With the Mac's own time and its offset: read by people, and right after a trip too.
    nonisolated private static var stamp: Date.ISO8601FormatStyle {
        Date.ISO8601FormatStyle(includingFractionalSeconds: true, timeZone: .current)
    }

    nonisolated static func line(_ entry: Entry) -> String {
        let written: Date =
            switch entry.state {
            case .waiting: entry.asked
            case .running: entry.started ?? entry.asked
            default: entry.ended ?? entry.asked
            }
        let seconds = entry.duration.map { String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), $0) } ?? ""
        return [
            written.formatted(stamp), entry.id, entry.source.rawValue, entry.state.rawValue, seconds,
            clean(entry.title), clean(entry.subject), entry.detail,
        ].joined(separator: "\t")
    }

    nonisolated static func append(_ lines: [String], to file: URL?) {
        guard let file, !lines.isEmpty else { return }
        let data = Data((lines.joined(separator: "\n") + "\n").utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file)
        }
    }

    /// The entries of the file, and the file cut down to the ones kept once it has grown well past them.
    nonisolated static func read(_ file: URL, limit: Int = limit) -> [Entry] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        let lines = String(decoding: data, as: UTF8.self).split(separator: "\n")
        let entries = entries(lines)
        guard entries.count > limit else { return entries }
        let kept = Array(entries.suffix(limit))
        if entries.count > limit + limit / 10 {
            let ids = Set(kept.map(\.id))
            let left = lines.filter { line in
                line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).dropFirst().first
                    .map { ids.contains(String($0)) } ?? false
            }
            try? Data((left.joined(separator: "\n") + "\n").utf8).write(to: file, options: .atomic)
        }
        return kept
    }

    /// A start and its end make one entry. What never ended was cut short: NX Play crashed, or was killed.
    nonisolated static func entries(_ lines: [Substring]) -> [Entry] {
        var entries: [Entry] = []
        var places: [String: Int] = [:]
        let stamp = stamp
        for line in lines {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 8, let date = try? stamp.parse(fields[0]), let source = Source(rawValue: fields[2]),
                let state = State(rawValue: fields[3])
            else { continue }
            let id = fields[1]
            let started = Double(fields[4]).map { date.addingTimeInterval(-$0) }
            let place: Int
            if let known = places[id] {
                place = known
            } else {
                place = entries.count
                places[id] = place
                entries.append(
                    Entry(
                        id: id, source: source, title: fields[5], subject: fields[6], detail: "", state: state,
                        asked: started ?? date))
            }
            entries[place].state = state
            entries[place].detail = fields[7]
            switch state {
            case .waiting: break
            case .running: entries[place].started = date
            default:
                entries[place].started = started  // none for what takes no time
                entries[place].ended = date
            }
        }
        for index in entries.indices where entries[index].state.isActive { entries[index].state = .interrupted }
        return entries
    }
}

extension ActivityLog.Entry {
    /// The entry as a line to paste into a message: "2026-12-21 14:03:22  Extract  Celeste  done  3m 12s  waited 5m".
    public var text: String {
        [
            asked.formatted(
                Date.ISO8601FormatStyle(dateTimeSeparator: .space, timeZone: .current)
                    .year().month().day().time(includingFractionalSeconds: false)),
            source.title, title, subject, state.title, durationText, detail,
        ].filter { !$0.isEmpty }.joined(separator: "  ")
    }

    /// "0.4s", "3m 12s"; empty without one.
    public var durationText: String { duration.map(Self.text) ?? "" }

    /// Tenths below ten seconds: much of the background work takes less than one.
    public static func text(_ seconds: TimeInterval) -> String {
        seconds < 9.95 ? String(format: "%.1fs", seconds) : Job.duration(seconds)
    }
}

extension ActivityLog.Source {
    public var title: String {
        switch self {
        case .you: "You"
        case .background: "Background"
        case .remote: "Other Devices"
        }
    }
}

extension ActivityLog.State {
    public var title: String {
        switch self {
        case .waiting: "Waiting"
        case .running: "Running"
        case .done: "Done"
        case .warning: "Warning"
        case .failed: "Failed"
        case .cancelled: "Cancelled"
        case .interrupted: "Interrupted"
        }
    }
}
