import Foundation
import Testing

/// Switch 2 controllers (nxnative's DM_SW2) work only inside a game's Mac app, which has the Bluetooth usage
/// description nxnative's host needs: a play of the build says they stay off, and how to get them.
extension NXPlayScriptTests {
    @Test func aPlayWithoutTheMacAppSaysSwitch2ControllersStayOff() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(try nxplay(["--build-only"]).0 == 0)
        let (status, output) = try nxplay([], environment: ["NXPLAY_UPDATE": "current", "DM_SW2": "1"])
        #expect(status == 0, "\(output)")
        #expect(output.contains("Switch 2 controllers stay off when the game plays without its Mac app"), "\(output)")
        #expect(output.contains("host ran"), "\(output)")

        let off = try nxplay([], environment: ["NXPLAY_UPDATE": "current", "DM_SW2": "0"])
        #expect(!off.1.contains("Switch 2 controllers"), "\(off.1)")
    }
}
