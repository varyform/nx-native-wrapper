import SwiftUI

/// Local co-op: which player each controller is in a game, and the controllers connected now (in Settings › Games).
/// Each choice explains itself under its own row: one footer for them all was a wall of text. They're nxnative's
/// DM_PAD_MERGE, DM_KBD_PLAYER, DM_PAD_PRESS_TO_JOIN, DM_PAD_BACKGROUND and DM_FOCUS_KEEP.
struct ControllerSettings: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        Section {
            Picker(selection: $library.controllerPlayers) {
                Text("Each controller is a player").tag(Library.ControllerPlayers.each)
                Text("Keyboard is player 1").tag(Library.ControllerPlayers.keyboardOwn)
                Text("Keyboards join as one player").tag(Library.ControllerPlayers.keyboardsTogether)
                Text("Each keyboard joins as a player").tag(Library.ControllerPlayers.keyboardEach)
                Text("Every controller is player 1").tag(Library.ControllerPlayers.merged)
            } label: {
                Text("Players")
                Text(Self.explanation(library.controllerPlayers))
            }
            if library.controllerPlayers == .keyboardEach {
                InputMonitoringRow()
            }
            let merged = library.controllerPlayers == .merged
            if library.offersPressToJoin {
                Toggle(isOn: $library.pressesToJoin) {
                    Text("Press a button to join")
                    Text(
                        "A controller becomes a player at its first button press, the lowest player free, so you choose who is player 1: press on every controller before the game asks how many play."
                    )
                }
                .disabled(merged)
            }
            Toggle(isOn: $library.controllersInBackground) {
                Text("Controllers work while another app is in front")
                Text(
                    "The game keeps its controllers and keeps running beside another app; the keyboard and mouse go to that app. Games built with nxnative from 2026-12-01 on."
                )
            }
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
            Footer("They apply from a game\u{2019}s next start. A one-player game sees every controller as player 1.")
        }
    }

    private static func explanation(_ players: Library.ControllerPlayers) -> String {
        switch players {
        case .each:
            "Up to 8, in the order the controllers connected; the keyboard plays with player 1. A controller that disconnects gets its player back when it returns."
        case .keyboardOwn:
            "The keyboard on its own; the controllers are players 2 to 8, in the order they connected."
        case .keyboardsTogether:
            "The controllers are players from 1 on; the keyboards together are one more player, joining at a key press. Games built with nxnative from 2026-12-05 on."
        case .keyboardEach:
            "The controllers are players from 1 on; each keyboard is a player of its own, joining at a key press. Until NX Play has Input Monitoring, the keyboards are one player. Games built with nxnative from 2026-12-05 on."
        case .merged:
            "Every controller and the keyboard play player 1."
        }
    }
}
