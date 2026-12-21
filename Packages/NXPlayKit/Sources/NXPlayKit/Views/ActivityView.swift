import AppKit
import SwiftUI

/// Tools › Activity Log: NX Play's own log (ActivityLog), the latest first and by day.
public struct ActivityView: View {
    public static let windowID = "activity-log"

    @Environment(Library.self) private var library
    @State private var search = ""
    @State private var source: ActivityLog.Source?
    @State private var selection: Set<ActivityLog.Entry.ID> = []

    public init() {}

    public var body: some View {
        let shown = Self.shown(library.activity.entries, source: source, search: search)
        table(Self.days(shown))
            .overlay {
                if shown.isEmpty { empty }
            }
            .searchable(text: $search, prompt: "Game or action")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Show", selection: $source) {
                        Text("All").tag(ActivityLog.Source?.none)
                        ForEach(ActivityLog.Source.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                    .help("Everything, what you did, what NX Play did by itself, or what the iPhone app and paired Macs asked for")
                }
                ToolbarItemGroup {
                    Button("Copy", systemImage: "doc.on.doc") { copy(selection, of: shown) }
                        .disabled(shown.isEmpty)
                        .help(selection.isEmpty ? "Copy the lines shown" : "Copy the selected lines")
                    Button("Show in Finder", systemImage: "folder") {
                        library.activity.file.map { NSWorkspace.shared.activateFileViewerSelecting([$0]) }
                    }
                    .help("Show the log's file in Finder")
                }
            }
            .frame(minWidth: 720, minHeight: 320)
    }

    private func table(_ days: [Day]) -> some View {
        Table(of: ActivityLog.Entry.self, selection: $selection) {
            TableColumn("Time") { entry in
                Text(entry.asked, format: .dateTime.hour().minute().second())
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .width(min: 70, ideal: 84, max: 110)
            TableColumn("Action") { entry in
                HStack(spacing: 6) {
                    // one width, so the titles line up
                    Image(systemName: entry.source.symbol).frame(width: 18)
                    Text(entry.title).lineLimit(1)
                }
                .help(entry.source.title)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(entry.title), \(entry.source.title)")
            }
            .width(min: 140, ideal: 220)
            TableColumn("Game or Device") { Text($0.subject).lineLimit(1).help($0.subject) }
                .width(min: 100, ideal: 180)
            TableColumn("Result") { entry in
                Text(entry.state.title).foregroundStyle(entry.state.color).lineLimit(1)
            }
            .width(min: 70, ideal: 80)
            TableColumn("Duration") { DurationText(entry: $0) }
                .width(min: 60, ideal: 80)
            TableColumn("Details") { Text($0.detail).foregroundStyle(.secondary).lineLimit(1).help($0.detail) }
                .width(min: 120, ideal: 320)
        } rows: {
            ForEach(days) { day in
                Section(day.title) {
                    ForEach(day.entries) { TableRow($0) }
                }
            }
        }
        .contextMenu(forSelectionType: ActivityLog.Entry.ID.self) { ids in
            Button("Copy") { copy(ids, of: days.flatMap(\.entries)) }.disabled(ids.isEmpty)
        }
        .onCopyCommand {
            let text = Self.text(selection, of: days.flatMap(\.entries))
            return text.isEmpty ? [] : [NSItemProvider(object: text as NSString)]
        }
    }

    @ViewBuilder private var empty: some View {
        if search.isEmpty {
            ContentUnavailableView(
                "Nothing Here Yet", systemImage: "list.bullet.rectangle",
                description: Text("What you do in NX Play, and what it does by itself, is listed here."))
        } else {
            ContentUnavailableView.search(text: search)
        }
    }

    private func copy(_ ids: Set<ActivityLog.Entry.ID>, of entries: [ActivityLog.Entry]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Self.text(ids, of: entries), forType: .string)
    }

    /// The chosen lines, or all of them with none chosen, the oldest first as in the file.
    static func text(_ ids: Set<ActivityLog.Entry.ID>, of entries: [ActivityLog.Entry]) -> String {
        let chosen = entries.filter { ids.contains($0.id) }
        return (chosen.isEmpty ? entries : chosen).reversed().map(\.text).joined(separator: "\n")
    }

    // MARK: - What's shown

    /// The latest first; the search looks at everything a line shows.
    static func shown(_ entries: [ActivityLog.Entry], source: ActivityLog.Source?, search: String)
        -> [ActivityLog.Entry]
    {
        let words = search.split(separator: " ")
        return entries.filter { entry in
            guard source == nil || entry.source == source else { return false }
            let text = [entry.title, entry.subject, entry.detail, entry.state.title].joined(separator: " ")
            return words.allSatisfy { text.localizedStandardContains($0) }
        }
        // what is only told once it's over began before the entry above it
        .enumerated().sorted { ($0.element.asked, $0.offset) > ($1.element.asked, $1.offset) }.map(\.element)
    }

    struct Day: Identifiable {
        let id: Date
        let entries: [ActivityLog.Entry]

        var title: String {
            let calendar = Calendar.current
            if calendar.isDateInToday(id) { return "Today" }
            if calendar.isDateInYesterday(id) { return "Yesterday" }
            return id.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
        }
    }

    static func days(_ entries: [ActivityLog.Entry], calendar: Calendar = .current) -> [Day] {
        Dictionary(grouping: entries) { calendar.startOfDay(for: $0.asked) }
            .sorted { $0.key > $1.key }
            .map { Day(id: $0.key, entries: $0.value) }
    }
}

/// How long it took, counting while it runs.
private struct DurationText: View {
    let entry: ActivityLog.Entry

    var body: some View {
        Group {
            if entry.state == .running, let started = entry.started {
                TimelineView(.periodic(from: started, by: 1)) { context in
                    Text(Job.duration(context.date.timeIntervalSince(started)))
                }
            } else {
                Text(entry.durationText)
            }
        }
        .monospacedDigit()
    }
}

extension ActivityLog.Source {
    fileprivate var symbol: String {
        switch self {
        case .you: "person"
        case .background: "gearshape"
        case .remote: "iphone.and.arrow.forward"
        }
    }
}

extension ActivityLog.State {
    fileprivate var color: Color {
        switch self {
        case .failed: .red
        case .warning, .interrupted: .orange
        case .running: .accentColor
        case .waiting, .cancelled, .done: .secondary
        }
    }
}
