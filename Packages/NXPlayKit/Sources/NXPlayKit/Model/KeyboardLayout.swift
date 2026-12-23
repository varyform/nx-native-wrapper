import Carbon.HIToolbox
import Foundation

/// What the keyboard's keys are labeled in the Mac's layout. A game reads keys by where they are (nxnative's
/// dm/host/input_map.h goes by virtual key code), so its left stick is W A S D on a QWERTY keyboard and the same four
/// keys, Z Q S D, on an AZERTY one.
@MainActor enum KeyboardLayout {
    /// Sent to the distributed center when the player switches layouts.
    static let changed = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)

    /// The layout in use; while one without Latin letters is (Ukrainian, say), the Latin one last used, whose letters
    /// are on such a keyboard too.
    static var current: TISInputSource? { TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue() }

    /// The letter a key types without modifiers, in capitals as on the key; nil for a key that types nothing.
    static func label(_ key: Int, in layout: TISInputSource?) -> String? {
        guard let layout, let property = TISGetInputSourceProperty(layout, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { bytes in
            UCKeyTranslate(
                bytes.baseAddress!.assumingMemoryBound(to: UCKeyboardLayout.self), UInt16(key),
                UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                &deadKeys, characters.count, &length, &characters)
        }
        guard status == noErr, length > 0 else { return nil }
        let label = String(utf16CodeUnits: characters, count: length).uppercased()
        return label.contains { !$0.isWhitespace && $0.unicodeScalars.allSatisfy { $0.value >= 0x20 } } ? label : nil
    }
}
