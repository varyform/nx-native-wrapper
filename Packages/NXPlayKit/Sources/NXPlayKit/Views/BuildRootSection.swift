import SwiftUI

/// Settings › General: where new builds go, beside each game or in a folder of this Mac's own (Library+BuildRoot).
struct BuildRootSection: View {
    @Environment(Library.self) private var library
    /// The path the page opened with: opening it reads nothing again.
    @State private var shown: String?
    @State private var confirmingMove = false

    var body: some View {
        @Bindable var library = library
        let problem = library.buildRootPath.isEmpty ? nil : library.buildRootProblem(library.buildRootPath)
        Section {
            PathField(
                title: "Build folder", path: $library.buildRootPath, directory: true,
                isValid: library.buildRootPath.isEmpty ? nil : problem == nil, prompt: "Beside each game")
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            } else if library.buildRoot != nil, !library.gamesWithBuildsBeside.isEmpty {
                let beside = library.gamesWithBuildsBeside
                LabeledContent("\(beside.count) game\(beside.count == 1 ? "" : "s") still build beside the game files") {
                    Button("Move Their Builds Here\u{2026}") { confirmingMove = true }
                }
                // a whole library of builds from another drive is a copy of hundreds of GB
                .confirmationDialog(
                    "Move \(beside.count) build\(beside.count == 1 ? "" : "s") to the build folder?",
                    isPresented: $confirmingMove
                ) {
                    Button("Move") { beside.forEach { library.moveBuild($0, select: false) } }
                } message: {
                    Text(
                        "Each build goes with its saves, Mac app and IPAs, one game after another. On the same drive that\u{2019}s instant; from another drive each build is copied, then removed from beside the game, which for a big library can take hours. The games can\u{2019}t play while theirs moves."
                    )
                }
            }
            ForEach(library.formerBuildRootPaths, id: \.self) { path in
                FormerBuildRootRow(path: path)
            }
            if problem == nil, !library.buildRootPath.isEmpty, !library.offersBuildRoot {
                Label(
                    "This nxnative can\u{2019}t build there yet (it came on 2026-12-06): update it, or new builds go beside the games.",
                    systemImage: "exclamationmark.triangle"
                )
                .foregroundStyle(.orange)
            }
        } footer: {
            Footer(
                "Empty: each game\u{2019}s build goes into its own folder, as before. With a folder, a new build goes there instead, with its Mac app or IPA beside it: games on a big, slow or shared drive build and play from a fast one, and on a network share the builds stay this Mac\u{2019}s own. A game that has a build in its own folder keeps building there. The saves are in the build, so they go with it; change the folder and the old one\u{2019}s builds keep playing until you move them."
            )
        }
        // the games join their builds there; typed a letter at a time, so once the typing stops
        .task(id: library.buildRootPath) {
            guard let shown, shown != library.buildRootPath else {
                shown = library.buildRootPath
                return
            }
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled else { return }
            self.shown = library.buildRootPath
            library.settleBuildRoot()
            library.refreshInBackground()
        }
    }
}
