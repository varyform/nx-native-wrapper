import SwiftUI

/// Tools › Update All Builds…: why a game's build can take an hour, the games it builds, and whether to wait for the
/// power adapter.
struct UpdateAllView: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @AppStorage("updateAllOnlyWhilePluggedIn") private var onlyWhilePluggedIn = true
    @State private var onBattery = PowerSource.isOnBattery()

    var body: some View {
        let games = library.updatableGames
        let skips = library.updateSkips
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.largeTitle)
                    .foregroundStyle(.tint)
                Text("Update All Builds").font(.title2.bold())
            }
            explanation
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    if games.isEmpty {
                        Text(
                            "No game to build: every built game is busy, kept, or has nothing to build from."
                        )
                        .foregroundStyle(.secondary)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(games) { Text($0.name).lineLimit(1) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 140)
                    }
                    if let skipped = Self.skipped(skips) {
                        Text(skipped).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(4)
            }
            VStack(alignment: .leading, spacing: 4) {
                Toggle("Only while plugged in", isOn: $onlyWhilePluggedIn)
                Text(
                    onlyWhilePluggedIn && onBattery
                        ? "Your Mac is on battery: the first build starts when you plug it in."
                        : "On battery, the build that's running finishes and the next one waits until you plug in again."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(games.count == 1 ? "Update 1 Game" : "Update \(games.count) Games") {
                    library.updateAll(onlyWhilePluggedIn: onlyWhilePluggedIn)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(games.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 540)
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { _ in
            onBattery = PowerSource.isOnBattery()
        }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(
                "nxnative, which runs your games, gets fixes almost every day, and a game takes them in the next time it's built. Most of a build is compiling the game's shaders for your Mac's graphics, which takes from a few minutes to an hour. Shaders that didn't change are reused, but after an Xcode update every game compiles all of them again, once."
            )
            Text(
                "This builds all your games now, one after another, so none of them makes you wait when you want to play. A game that's already up to date takes a few seconds. Your Mac stays awake while a build runs, though the display can sleep: start it before bed, with your Mac plugged in."
            )
        }
    }

    /// "Skipped: 2 kept builds, 1 with nothing to build from."
    static func skipped(_ skips: (kept: Int, noFiles: Int)) -> String? {
        let parts = [
            skips.kept == 0 ? nil : skips.kept == 1 ? "1 kept build" : "\(skips.kept) kept builds",
            skips.noFiles == 0
                ? nil
                : skips.noFiles == 1
                    ? "1 game with nothing to build from"
                    : "\(skips.noFiles) games with nothing to build from",
        ].compactMap(\.self)
        return parts.isEmpty ? nil : "Skipped: " + parts.joined(separator: ", ") + "."
    }
}
