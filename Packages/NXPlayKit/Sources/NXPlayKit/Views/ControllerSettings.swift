import SwiftUI

/// Local co-op: which player each controller is in a game, and the controllers connected now (in Settings › Games).
struct ControllerSettings: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        Section {
            Picker("Players", selection: $library.controllerPlayers) {
                Text("Each controller is a player").tag(Library.ControllerPlayers.each)
                Text("Keyboard is player 1, controllers from player 2").tag(
                    Library.ControllerPlayers.keyboardOwn)
                Text("Keyboards are one more player, joining at a key press").tag(
                    Library.ControllerPlayers.keyboardsTogether)
                Text("Each keyboard is a player, joining at a key press").tag(
                    Library.ControllerPlayers.keyboardEach)
                Text("Every controller is player 1").tag(Library.ControllerPlayers.merged)
            }
            let merged = library.controllerPlayers == .merged
            if library.offersPressToJoin {
                Toggle("Press a button to join", isOn: $library.pressesToJoin)
                    .disabled(merged)
            }
            Toggle("Controllers work while another app is in front", isOn: $library.controllersInBackground)
            let joinsByPress = library.pressesToJoin && library.offersPressToJoin && !merged
            let players = library.gamepad.players
            if players.isEmpty {
                Text("No controller connected").foregroundStyle(.secondary)
            }
            ForEach(players) { player in
                LabeledContent(player.name) {
                    Text(
                        joinsByPress
                            ? "Joins at its first button press"
                            : player.number.map { "Player \($0)" } ?? "Not used (8 players at most)"
                    )
                    .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Controllers")
        } footer: {
            Footer(
                "In a game each controller is a player of its own, in the order they connected: the first is player 1, together with the keyboard, the next player 2, up to 8. A controller that disconnects gets its player back when it returns. With keyboards as players of their own, the controllers are players from 1 on and the keyboards join at their first key press, together as one player or each keyboard as its own; each keyboard needs Input Monitoring, which the first play asks for (allow NX Play in System Settings \u{203A} Privacy & Security \u{203A} Input Monitoring, then start the game again; until then the keyboards are one player). Both need a game built with nxnative from 2026-12-05 on. A one-player game sees every controller as player 1. With Press a button to join, a controller becomes a player at its first button press instead, taking the lowest player free, so you choose who is player 1: press on every controller before the game asks how many play. It shows once a game built with a recent nxnative offers it, and doesn't apply when every controller is player 1. With Controllers work while another app is in front, a game keeps its controllers and keeps running when you switch to another app, with its window still in view; the keyboard and mouse go to the app in front, and minimizing the game still pauses it. It needs a game built with nxnative from 2026-12-01 on. The settings apply from a game's next start (nxnative's DM_PAD_MERGE, DM_KBD_PLAYER, DM_PAD_PRESS_TO_JOIN, DM_PAD_BACKGROUND and DM_FOCUS_KEEP)."
            )
        }
    }
}
