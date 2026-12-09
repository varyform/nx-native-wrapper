import Foundation

/// The 16 standard Switch buttons, then the back buttons of Switch 2 controllers (Pro Controller 2, Joy-Con 2
/// charging grip), named as nxnative's DM_PAD_MAP names them (dm/host/input_map.h).
public enum SwitchButton: String, CaseIterable, Identifiable, Sendable {
    case a = "A", b = "B", x = "X", y = "Y"
    case leftStick = "LS", rightStick = "RS"
    case l = "L", r = "R", zl = "ZL", zr = "ZR"
    case plus = "Plus", minus = "Minus"
    case left = "Left", up = "Up", right = "Right", down = "Down"
    case gl = "GL", gr = "GR"

    public var id: String { rawValue }

    /// A back button has no Switch button of its own: it presses nothing until the map names one, and no button
    /// can press it.
    public var isBackButton: Bool { self == .gl || self == .gr }

    /// What a button can press: the standard ones.
    public static let targets = allCases.filter { !$0.isBackButton }

    /// What it presses with no map: itself, or nothing for a back button.
    var standard: SwitchButton? { isBackButton ? nil : self }

    public var title: String {
        switch self {
        case .a, .b, .x, .y, .l, .r, .zl, .zr, .gl, .gr: rawValue
        case .leftStick: "Left stick press"
        case .rightStick: "Right stick press"
        case .plus: "+"
        case .minus: "\u{2212}"
        case .left: "D-pad left"
        case .up: "D-pad up"
        case .right: "D-pad right"
        case .down: "D-pad down"
        }
    }

    /// Where the face buttons sit: controllers with other labels map by place, so the button there is the one meant.
    public var place: String? {
        switch self {
        case .a: "right"
        case .b: "bottom"
        case .x: "top"
        case .y: "left"
        default: nil
        }
    }
}

/// nxnative's controller button map (DM_PAD_MAP): which Switch button each standard button presses, or none, after
/// the controller's own mapping. That mapping takes a Nintendo controller's buttons by their labels and any other's by
/// their place (dm/host/pad_apple.h), so an Xbox controller's bottom button is B unless the map swaps it. It applies to
/// every controller, not the keyboard.
public struct ButtonMap: Equatable, Sendable {
    /// What each button presses, in SwitchButton.allCases order; nil for nothing.
    private var targets: [SwitchButton?] = SwitchButton.allCases.map(\.standard)

    public init() {}

    /// A value the host takes whole, as nxnative's Mac launcher checks a saved one (input_map_valid): names in any
    /// case, `none` for nothing, a later entry over an earlier one. Empty is the controllers as they are.
    public init?(spec: String) {
        var entries = spec.split(separator: ",", omittingEmptySubsequences: false)
        if entries.last?.isEmpty == true { entries.removeLast() }
        for entry in entries {
            let parts = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, let button = Self.button(parts[0]) else { return nil }
            if parts[1].lowercased() == "none" {
                self[button] = nil
            } else if let target = Self.button(parts[1]), !target.isBackButton {
                self[button] = target
            } else {
                return nil
            }
        }
    }

    private static func button(_ name: Substring) -> SwitchButton? {
        SwitchButton.allCases.first { $0.rawValue.caseInsensitiveCompare(name) == .orderedSame }
    }

    public subscript(button: SwitchButton) -> SwitchButton? {
        get { targets[SwitchButton.allCases.firstIndex(of: button)!] }
        set { targets[SwitchButton.allCases.firstIndex(of: button)!] = newValue }
    }

    /// DM_PAD_MAP's value: only the buttons that changed, empty for none.
    public var spec: String {
        SwitchButton.allCases.compactMap { button in
            let target = self[button]
            return target == button.standard ? nil : "\(button.rawValue)=\(target?.rawValue ?? "none")"
        }.joined(separator: ",")
    }

    public var isDefault: Bool { spec.isEmpty }

    /// Xbox and PlayStation controllers by their labels: the bottom button is A, as printed. A Nintendo controller
    /// has its A and B swapped instead.
    public static let swappedFaceButtons: ButtonMap = {
        var map = ButtonMap()
        map[.a] = .b
        map[.b] = .a
        map[.x] = .y
        map[.y] = .x
        return map
    }()
}
