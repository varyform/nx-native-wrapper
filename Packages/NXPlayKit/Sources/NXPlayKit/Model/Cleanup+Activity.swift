import Foundation

/// What Free Up Space writes in NX Play's own log.
extension Cleanup {
    func logScan() {
        guard let id = scanID else { return }
        scanID = nil
        activity?.end(id, detail: Library.size(files.reduce(0) { $0 + $1.size }))
    }

    /// The games the files are of: the first few by name, as all of them can go at once.
    func names(of files: [CleanupFile]) -> String {
        let urls = Set(files.map(\.url))
        let names = groups.filter { $0.files.contains { urls.contains($0.url) } }.map(\.game.name)
        let shown = names.prefix(5).joined(separator: ", ")
        return names.count > 5 ? "\(shown) and \(names.count - 5) more" : shown
    }

    func logDeletion(_ id: ActivityLog.Entry.ID, count: Int, size: Int64, failures: [URL: String]) {
        let removed = "\(Library.count(count, "item")), \(Library.size(size))"
        guard !failures.isEmpty else { return activity?.end(id, detail: removed) ?? () }
        let kept = failures.map { "\($0.key.lastPathComponent) (\($0.value))" }.sorted().joined(separator: "; ")
        activity?.end(id, count == 0 ? .failed : .warning, detail: "\(removed); not removed: \(kept)")
    }
}
