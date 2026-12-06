import SwiftUI

/// A build folder set before, still holding games' builds (Library+FormerBuildRoots): its games play from it until
/// their builds move to the folder set now, or back beside them with none set. Forget leaves them there, unseen.
struct FormerBuildRootRow: View {
    @Environment(Library.self) private var library
    let path: String
    @State private var confirming = false

    var body: some View {
        let games = library.gamesWithBuilds(in: path)
        let back = library.buildRootPath.isEmpty
        let connected = GameScanner.isDirectory(Library.buildRootURL(path))
        LabeledContent {
            HStack {
                if connected, !games.isEmpty, !library.buildRootIsMissing {
                    Button(back ? "Move Them Beside Their Games\u{2026}" : "Move Them Here\u{2026}") { confirming = true }
                }
                Button("Forget") { library.forgetFormerBuildRoot(path) }
            }
        } label: {
            Text(
                connected
                    ? "\(games.count) game\(games.count == 1 ? "" : "s") still play from the build folder set before"
                    : "The build folder set before isn\u{2019}t connected")
            Text((path as NSString).abbreviatingWithTildeInPath)
        }
        .confirmationDialog(
            back
                ? "Move \(games.count) build\(games.count == 1 ? "" : "s") beside \(games.count == 1 ? "its game" : "their games")?"
                : "Move \(games.count) build\(games.count == 1 ? "" : "s") to the build folder?",
            isPresented: $confirming
        ) {
            Button("Move") { games.forEach { library.moveBuild($0, select: false) } }
        } message: {
            Text(
                "Each build goes with its saves, Mac app and IPAs, one game after another; across drives each is copied, then removed from where it was. Forget leaves them there instead, out of the library: their games build anew."
            )
        }
    }
}
