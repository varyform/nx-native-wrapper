import Carbon.HIToolbox
import Testing

@testable import NXPlayKit

/// The Game Controls window's keys, as the Mac's keyboard layout labels them (issue #46).
@MainActor @Suite struct KeyboardLayoutTests {
    /// A layout macOS comes with, turned on or not.
    private func layout(_ name: String) throws -> TISInputSource {
        let filter = [kTISPropertyInputSourceID as String: "com.apple.keylayout.\(name)"] as CFDictionary
        let found = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]
        return try #require(found?.first)
    }

    private func keys(_ name: String) throws -> [String] {
        let layout = try layout(name)
        return ControlsView.controls.flatMap { $0.keys.map { $0.label(in: layout) } }
    }

    @Test func qwertyKeepsItsLetters() throws {
        #expect(try keys("US").starts(with: ["W", "A", "S", "D", "←"]))
    }

    @Test func azertyShowsItsOwn() throws {
        let keys = try keys("French")
        #expect(keys.starts(with: ["Z", "Q", "S", "D", "←"]))  // the left stick
        #expect(keys.contains("⌘Q"))  // a shortcut goes by its letter, not by its place
        let layout = try layout("French")
        #expect(KeyboardLayout.label(kVK_ANSI_Q, in: layout) == "A")  // L
        #expect(KeyboardLayout.label(kVK_ANSI_Z, in: layout) == "W")  // ZL
    }

    @Test func qwertzSwapsZ() throws {
        #expect(KeyboardLayout.label(kVK_ANSI_Z, in: try layout("German")) == "Y")
    }

    @Test func noLayoutFallsBackToQwerty() {
        #expect(ControlsView.controls[0].keys.map { $0.label(in: nil) } == ["W", "A", "S", "D"])
        #expect(KeyboardLayout.label(kVK_Return, in: KeyboardLayout.current) == nil)
    }
}
