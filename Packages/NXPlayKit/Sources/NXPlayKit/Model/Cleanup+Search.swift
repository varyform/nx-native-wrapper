import Foundation

/// Free Up Space's search: the library's, by name, title ID or folder name.
extension Cleanup {
    /// Find Games… (⌘F): puts the cursor in the search field.
    public func findGames() { searchRequests += 1 }

    public var isSearching: Bool { !search.allSatisfy(\.isWhitespace) }

    public var shownGroups: [CleanupGroup] {
        guard isSearching else { return groups }
        let found = Set(
            Library.filtered(groups.map(\.game), search: search, filter: .all, needsAttention: { _ in false })
                .map(\.id))
        return groups.filter { found.contains($0.id) }
    }

    /// What belongs to no game has no name to search for.
    public var shownExtras: [CleanupFile] { isSearching ? [] : extras }

    var shownFiles: [CleanupFile] { shownGroups.flatMap(\.files) + shownExtras }

    /// Picked but not among the games the search shows: Delete takes these too, so the window says so.
    public var hiddenSelection: [CleanupFile] {
        guard isSearching else { return [] }
        let shown = Set(shownFiles.map(\.url))
        return selectedFiles.filter { !shown.contains($0.url) }
    }
}
