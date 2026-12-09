import SwiftUI

/// Settings › Games › Buttons: the map every game's controllers use unless the game has its own.
struct GlobalButtonMapSection: View {
    @Environment(Library.self) private var library

    var body: some View {
        Section {
            ButtonMapRow(
                map: Binding(get: { library.buttonMap }, set: { library.buttonMap = $0 ?? ButtonMap() }),
                follows: nil)
        } header: {
            Text("Buttons")
        } footer: {
            Text(
                "A controller without Nintendo\u{2019}s labels, such as an Xbox or PlayStation one, goes by place, as on a Switch: its bottom button is B. Swap A/B and X/Y makes it go by its labels; on a Nintendo controller it swaps them. The keyboard keeps its keys. A game can have its own in Game Settings \u{203A} Controls. Games built with nxnative from 2026-12-04 on."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

/// Game Settings' Buttons: the global map, or the game's own, which its Mac app uses too.
struct GameButtonMapSection: View {
    let game: Game
    @Environment(Library.self) private var library
    /// false when the game's build is from before remapping, which a footer's date alone left to the player to work out.
    @State private var hostTakesMap: Bool?

    var body: some View {
        Section {
            ButtonMapRow(
                map: Binding(
                    get: { library.ownButtonMap(for: game) }, set: { library.setOwnButtonMap($0, for: game) }),
                follows: library.buttonMap)
        } footer: {
            if hostTakesMap == false {
                Label(
                    "This game\u{2019}s build is from before button remapping: rebuild it (Game \u{203A} Rebuild) to use these.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("Which Switch button each of a controller\u{2019}s buttons presses.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: game.id) {
            let game = game
            hostTakesMap = await Task.detached { Library.hostTakesButtonMap(game) }.value
        }
    }
}

/// The controllers as they are, A/B and X/Y swapped, or a map of one's own; with `follows`, the global map too.
private struct ButtonMapRow: View {
    /// nil follows the global map.
    @Binding var map: ButtonMap?
    /// The global map a game follows; nil in Settings, which has no global to follow.
    let follows: ButtonMap?
    @State private var editing = false

    private enum Choice: Hashable { case global, asIs, swapped, custom }

    private static func choice(_ map: ButtonMap) -> Choice {
        map.isDefault ? .asIs : map == .swappedFaceButtons ? .swapped : .custom
    }

    private static func name(_ map: ButtonMap) -> String {
        switch choice(map) {
        case .asIs, .global: "as the controller has them"
        case .swapped: "A/B and X/Y swapped"
        case .custom: "custom"
        }
    }

    var body: some View {
        let current = map.map(Self.choice) ?? (follows == nil ? .asIs : .global)
        HStack {
            Picker("Buttons", selection: Binding(get: { current }, set: { pick($0) })) {
                if let follows { Text("Global setting (\(Self.name(follows)))").tag(Choice.global) }
                Text("As the controller has them").tag(Choice.asIs)
                Text("Swap A/B and X/Y").tag(Choice.swapped)
                Text(current == .custom ? "Custom" : "Custom\u{2026}").tag(Choice.custom)
            }
            if current == .custom {
                Button("Edit\u{2026}") { editing = true }
            }
        }
        .sheet(isPresented: $editing) {
            ButtonMapEditor(draft: map ?? follows ?? ButtonMap()) { map = $0 }
        }
    }

    private func pick(_ choice: Choice) {
        switch choice {
        case .global: map = nil
        case .asIs: map = ButtonMap()
        case .swapped: map = .swappedFaceButtons
        case .custom: editing = true
        }
    }
}

/// What each of the 16 buttons presses, or nothing, and what a Switch 2 controller's back buttons press.
private struct ButtonMapEditor: View {
    @State var draft: ButtonMap
    let done: (ButtonMap) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    ForEach(SwitchButton.targets) { button in row(button) }
                } header: {
                    Text("Each button presses")
                } footer: {
                    Text(
                        "A controller without Nintendo\u{2019}s labels goes by place: its button on the right is A, the bottom one B, the top one X and the left one Y."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Section {
                    ForEach(SwitchButton.allCases.filter(\.isBackButton)) { button in row(button) }
                } header: {
                    Text("Back buttons")
                } footer: {
                    Text(
                        "GL and GR on a Switch 2 Pro Controller or Joy-Con 2 charging grip press nothing unless you choose a button. Games built with nxnative from 2026-12-09 on."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Button("As the Controller Has Them") { draft = ButtonMap() }.disabled(draft.isDefault)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Done") {
                    done(draft)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 440, height: 600)
    }

    private func row(_ button: SwitchButton) -> some View {
        Picker(selection: Binding(get: { draft[button] }, set: { draft[button] = $0 })) {
            ForEach(SwitchButton.targets) { Text($0.title).tag(Optional($0)) }
            Divider()
            Text("Nothing").tag(SwitchButton?.none)
        } label: {
            Text(button.place.map { "\(button.title) (\($0))" } ?? button.title)
                .fontWeight(draft[button] == button.standard ? .regular : .semibold)
        }
    }
}
