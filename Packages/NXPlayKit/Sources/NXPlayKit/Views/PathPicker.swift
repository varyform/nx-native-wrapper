import AppKit
import UniformTypeIdentifiers

@MainActor
enum PathPicker {
    static func choose(directory: Bool, startingAt path: String?) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = directory
        panel.canChooseFiles = !directory
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = !directory  // prod.keys usually lives in ~/.switch
        if let path, !path.isEmpty {
            let url = URL(filePath: (path as NSString).expandingTildeInPath)
            panel.directoryURL = directory ? url : url.deletingLastPathComponent()
        }
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// One file of these types.
    static func choose(fileOf types: [UTType]) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = types
        return panel.runModal() == .OK ? panel.url : nil
    }
}
