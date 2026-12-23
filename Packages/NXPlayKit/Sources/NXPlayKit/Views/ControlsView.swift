import Carbon.HIToolbox
import SwiftUI

/// The Mac host's game controls (nxnative dm/host/front_mac.m), in a window to keep beside the game.
public struct ControlsView: View {
    public static let windowID = "controls"

    enum Key: Hashable {
        /// Named the same on every keyboard, or a shortcut, which goes by its letter.
        case named(String)
        /// A letter the game reads by its place: its virtual key code, and its label on a QWERTY keyboard.
        case letter(Int, String)

        @MainActor func label(in layout: TISInputSource?) -> String {
            switch self {
            case .named(let name): name
            case .letter(let code, let qwerty): KeyboardLayout.label(code, in: layout) ?? qwerty
            }
        }
    }

    struct Control: Identifiable {
        let keys: [Key]
        let action: LocalizedStringKey
        var id: [Key] { keys }
    }

    static let controls: [Control] = [
        Control(
            keys: [
                .letter(kVK_ANSI_W, "W"), .letter(kVK_ANSI_A, "A"),
                .letter(kVK_ANSI_S, "S"), .letter(kVK_ANSI_D, "D"),
            ],
            action: "Left stick"),
        Control(keys: [.named("←"), .named("↑"), .named("↓"), .named("→")], action: "D-pad"),
        Control(
            keys: [.named("⇧"), .named("←"), .named("↑"), .named("↓"), .named("→")],
            action: "Right stick (arrows with Shift held)"),
        Control(
            keys: [
                .letter(kVK_ANSI_J, "J"), .letter(kVK_ANSI_K, "K"),
                .letter(kVK_ANSI_U, "U"), .letter(kVK_ANSI_I, "I"),
            ],
            action: "A / B / X / Y"),
        Control(keys: [.letter(kVK_ANSI_Q, "Q"), .letter(kVK_ANSI_E, "E")], action: "L / R"),
        Control(keys: [.letter(kVK_ANSI_Z, "Z"), .letter(kVK_ANSI_C, "C")], action: "ZL / ZR"),
        Control(
            keys: [.letter(kVK_ANSI_F, "F"), .letter(kVK_ANSI_G, "G")],
            action: "Press left stick / press right stick"),
        Control(keys: [.named("Return"), .named("Tab")], action: "+ / −"),
        Control(keys: [.named("Space")], action: "Shake the controller (while held)"),
        Control(keys: [.named("Click")], action: "Touchscreen"),
        Control(keys: [.named("⌃⌘F")], action: "Toggle full screen"),
        Control(keys: [.named("⌘Q")], action: "Quit the game"),
    ]

    @State private var layout = KeyboardLayout.current

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow {
                    Text("Key")
                    Text("Switch button")
                }
                .font(.headline)
                .foregroundStyle(.secondary)
                Divider()
                ForEach(Self.controls) { control in
                    GridRow {
                        HStack(spacing: 4) {
                            ForEach(control.keys, id: \.self) { KeyCap($0.label(in: layout)) }
                        }
                        Text(control.action)
                    }
                }
            }
            Text(
                "Controllers are detected automatically, with buttons by position (right A, bottom B, top X, left Y). Extra controllers become extra players for local co-op."
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(width: 440)
        .onReceive(DistributedNotificationCenter.default().publisher(for: KeyboardLayout.changed)) { _ in
            layout = KeyboardLayout.current
        }
    }
}

private struct KeyCap: View {
    let key: String

    init(_ key: String) { self.key = key }

    var body: some View {
        Text(verbatim: key)
            .font(.callout.monospaced().weight(.medium))
            .padding(.horizontal, 6)
            .frame(minWidth: 24, minHeight: 22)
            .background(RoundedRectangle(cornerRadius: 5).fill(.quaternary))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
    }
}

/// Opens the controls window; for menus and toolbars (openWindow needs a view's environment).
public struct ControlsButton: View {
    @Environment(\.openWindow) private var openWindow

    public init() {}

    public var body: some View {
        Button {
            openWindow(id: ControlsView.windowID)
        } label: {
            Label("Game Controls", systemImage: "keyboard")
        }
        .help("Keyboard and controller controls in the game")
    }
}
