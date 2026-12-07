import Foundation
import GameController
import Testing

@testable import NXPlayKit

@Suite struct GamepadTests {
    @Test func namesAGenericControllerByItsKind() {
        // an Xbox controller on a USB cable: its USB product name is just "Controller"
        #expect(
            Gamepad.displayName(vendor: "Controller", category: GCProductCategoryXboxOne)
                == "Xbox Controller")
        #expect(
            Gamepad.displayName(vendor: nil, category: GCProductCategoryDualSense) == "DualSense")
        #expect(
            Gamepad.displayName(vendor: " ", category: GCProductCategoryDualShock4) == "DualShock 4"
        )
        // a generic HID pad has no better name
        #expect(
            Gamepad.displayName(vendor: "USB Gamepad", category: GCProductCategoryHID)
                == "USB Gamepad")
        #expect(Gamepad.displayName(vendor: nil, category: GCProductCategoryHID) == "Controller")
    }

    /// nxnative's dm/host/pad_apple.h: only Nintendo pads are named by their labels.
    @Test func onlyNintendoPadsGoByTheirLabels() {
        #expect(Gamepad.usesLabels(category: "Switch Pro Controller"))
        #expect(Gamepad.usesLabels(category: "Nintendo Switch Joy-Con (L/R)"))
        #expect(Gamepad.usesLabels(category: "Nintendo Switch Joy-Con (R)"))

        #expect(!Gamepad.usesLabels(category: GCProductCategoryXboxOne))
        #expect(!Gamepad.usesLabels(category: GCProductCategoryDualSense))
        #expect(!Gamepad.usesLabels(category: GCProductCategoryHID))
    }

    /// nxnative's Buttons by letter (DM_PAD_LETTERS): any pad goes by its names, a Nintendo pad as before.
    @Test func buttonsByLetterNameEveryPadsButtons() {
        #expect(!Gamepad.goesByName(category: GCProductCategoryXboxOne, letters: false))
        #expect(Gamepad.goesByName(category: GCProductCategoryXboxOne, letters: true))
        #expect(Gamepad.goesByName(category: GCProductCategoryDualSense, letters: true))
        #expect(Gamepad.goesByName(category: "Switch Pro Controller", letters: false))
        #expect(Gamepad.goesByName(category: "Switch Pro Controller", letters: true))
    }

    @MainActor @Test func theGlobalSettingReachesTheGamepad() {
        let suite = testDefaultsName()
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        let library = Library(defaults: UserDefaults(suiteName: suite)!, isScreenshot: true)
        #expect(!library.gamepad.letters)
        library.setGlobal("1", for: Library.padLetters)
        #expect(library.gamepad.letters)
        library.setGlobal(nil, for: Library.padLetters)
        #expect(!library.gamepad.letters)
    }

    @Test func keepsAControllersOwnName() {
        #expect(
            Gamepad.displayName(
                vendor: "Xbox Wireless Controller", category: GCProductCategoryXboxOne)
                == "Xbox Wireless Controller")
        #expect(
            Gamepad.displayName(
                vendor: "DualSense Wireless Controller", category: GCProductCategoryDualSense)
                == "DualSense Wireless Controller")
        #expect(
            Gamepad.displayName(vendor: "8BitDo Pro 2", category: GCProductCategoryHID)
                == "8BitDo Pro 2")
    }
}
