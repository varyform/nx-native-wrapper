import Foundation
import Observation

/// NX Play's own log: what the player asked for and what NX Play did by itself, with when, how long it took and how it
/// ended. A build's or a game's output is the job's own log (LogBuffer); this one says that it ran. Tools › Activity Log
/// shows it, and it's kept as text in ~/Library/Logs/NX Play (ActivityLog+File.swift), so what happened overnight, or
/// before a crash, can still be read the day after.
@MainActor @Observable
public final class ActivityLog {
    /// Who asked for it.
    public enum Source: String, CaseIterable, Sendable {
        case you, background
        /// The iPhone app or a paired Mac.
        case remote
    }

    public enum State: String, Sendable {
        /// A build in the queue.
        case waiting
        case running = "started"
        case done, warning, failed, cancelled
        /// NX Play quit, or crashed, before it ended.
        case interrupted

        var isActive: Bool { self == .waiting || self == .running }
    }

    public struct Entry: Identifiable, Equatable, Sendable {
        public let id: String
        public let source: Source
        public let title: String
        /// The game, when it's about one; else the device, Mac or drive.
        public let subject: String
        public internal(set) var detail: String
        public internal(set) var state: State
        /// When it was asked for: a build may wait its turn after that.
        public internal(set) var asked: Date
        /// When the work began; nil while it waits, and for what takes no time.
        public internal(set) var started: Date?
        public internal(set) var ended: Date?

        /// How long the work took; nil while it goes on, and for what takes no time.
        public var duration: TimeInterval? {
            guard let started, let ended else { return nil }
            return max(0, ended.timeIntervalSince(started))
        }
    }

    /// In the order they were asked for, the latest last.
    public private(set) var entries: [Entry] = []

    /// The entries kept, months of them: the file and the window's list stay quick to read.
    nonisolated static let limit = 5000

    /// nil keeps the log in memory only: tests and screenshot mode.
    public let file: URL?
    /// The lines written while the file is still being read; nil once it was.
    @ObservationIgnored private var unwritten: [String]?
    /// Settings changing now, by game and name (settingChanged).
    @ObservationIgnored private var changes: [[String]: SettingChange] = [:]

    init(file: URL? = nil) {
        self.file = file
        unwritten = file == nil ? nil : []
    }

    // MARK: - Work that takes time

    /// Asked for, but waiting its turn; `start` when it begins.
    func wait(_ source: Source, _ title: String, subject: String = "", detail: String = "") -> Entry.ID {
        add(Entry(
            id: Self.newID(), source: source, title: title, subject: subject, detail: Self.clean(detail),
            state: .waiting, asked: .now))
    }

    func start(_ id: Entry.ID) {
        update(id) {
            $0.started = .now
            $0.state = .running
        }
    }

    func begin(_ source: Source, _ title: String, subject: String = "", detail: String = "") -> Entry.ID {
        let now = Date.now
        return add(Entry(
            id: Self.newID(), source: source, title: title, subject: subject, detail: Self.clean(detail),
            state: .running, asked: now, started: now))
    }

    /// Said once it ends, with how it ended.
    func note(_ detail: String, on id: Entry.ID) {
        guard let index = index(of: id), entries[index].state.isActive else { return }
        entries[index].detail = Self.joined(entries[index].detail, detail)
    }

    /// How it ended; an entry that already did stays as it is.
    func end(_ id: Entry.ID, _ state: State = .done, detail: String = "", at date: Date = .now) {
        guard let index = index(of: id), entries[index].state.isActive else { return }
        update(id) {
            $0.state = state
            $0.ended = date
            $0.detail = Self.joined($0.detail, detail)
        }
    }

    /// Done, without a duration: a moment that needed something looked up before it could be told.
    func endAtOnce(_ id: Entry.ID, detail: String) {
        guard let index = index(of: id), entries[index].state.isActive else { return }
        update(id) {
            $0.state = .done
            $0.started = nil
            $0.ended = $0.asked
            $0.detail = Self.joined($0.detail, detail)
        }
    }

    // MARK: - What is only known once it's over

    /// `since`: when it began, for what took time.
    func record(
        _ source: Source, _ title: String, subject: String = "", detail: String = "", state: State = .done,
        since: Date? = nil
    ) {
        add(Entry(
            id: Self.newID(), source: source, title: title, subject: subject, detail: Self.clean(detail), state: state,
            asked: since ?? .now, started: since, ended: .now))
    }

    private struct SettingChange {
        let from: String
        var to: String
        var writing: Task<Void, Never>
    }

    /// A setting changed: one entry once it stays put, as a path is typed key by key and a slider dragged through every
    /// value; none when it ends where it began.
    func settingChanged(_ name: String, from: String, to: String, game: String = "") {
        let key = [game, name]
        let first = changes[key]?.from ?? from
        changes[key]?.writing.cancel()
        let writing = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.settle(key)
        }
        changes[key] = SettingChange(from: first, to: to, writing: writing)
    }

    private func settle(_ key: [String]) {
        guard let change = changes.removeValue(forKey: key), change.from != change.to else { return }
        let from = change.from.isEmpty ? "not set" : change.from, to = change.to.isEmpty ? "not set" : change.to
        record(.you, "Change Setting", subject: key[0], detail: "\(key[1]): \(from) → \(to)")
    }

    /// The settings still changing, at once: NX Play is quitting.
    func settleChanges() {
        for (key, change) in changes {
            change.writing.cancel()
            settle(key)
        }
    }

    /// NX Play is quitting: what still runs ends with it.
    func quit() {
        settleChanges()
        for entry in entries where entry.state.isActive { end(entry.id, .interrupted, detail: "NX Play quit") }
        record(.you, "Quit NX Play")
        flush()
    }

    #if DEBUG
        /// Screenshot mode: sample entries in place of its own launch's, and of the settings it was given.
        func showScreenshot(_ entries: [Entry]) {
            changes.values.forEach { $0.writing.cancel() }
            changes = [:]
            self.entries = entries
        }
    #endif

    // MARK: - Entries

    @discardableResult
    private func add(_ entry: Entry) -> Entry.ID {
        entries.append(entry)
        // a tenth at a time, so a full log isn't moved up at every entry
        if entries.count > Self.limit + Self.limit / 10 { entries.removeFirst(entries.count - Self.limit) }
        write(entry)
        return entry.id
    }

    private func update(_ id: Entry.ID, _ change: (inout Entry) -> Void) {
        guard let index = index(of: id) else { return }
        change(&entries[index])
        write(entries[index])
    }

    /// From the end: what still runs is among the latest.
    private func index(of id: Entry.ID) -> Int? { entries.lastIndex { $0.id == id } }

    private static func newID() -> String { String(UUID().uuidString.prefix(8)).lowercased() }

    static func joined(_ a: String, _ b: String) -> String {
        [a, clean(b)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// One line, without the user name and password a Git remote's address can carry: the log is there to be shared.
    nonisolated static func clean(_ text: String) -> String {
        text.replacing(/:\/\/[^\/@\s]+@/, with: "://")
            .split(whereSeparator: { $0.isNewline || $0 == "\t" }).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: - The file

    /// Reads what earlier launches wrote, off the main thread; what happens meanwhile is written after it.
    func load() async {
        guard let file, unwritten != nil else { return }
        let earlier = await Task.detached(priority: .utility) { Self.read(file) }.value
        guard unwritten != nil else { return }  // quit meanwhile
        entries = earlier + entries
        flush()
    }

    private func write(_ entry: Entry) {
        guard file != nil else { return }
        let line = Self.line(entry)
        if unwritten == nil { Self.append([line], to: file) } else { unwritten?.append(line) }
    }

    private func flush() {
        guard let lines = unwritten else { return }
        unwritten = nil
        Self.append(lines, to: file)
    }
}
