import Testing

@testable import NXPlayKit

/// nxnative's DM_PAD_MAP, read and written as its host does (dm/host/input_map.h).
struct ButtonMapTests {
    @Test func readsWhatTheHostTakesWholeAndNothingElse() throws {
        let map = try #require(ButtonMap(spec: "a=B,zl=none,Plus=Minus,A=X,"))
        #expect(map[.a] == .x)  // a later entry wins
        #expect(map[.zl] == nil && map[.plus] == .minus && map[.b] == .b)
        #expect(ButtonMap(spec: "")?.isDefault == true)
        for bad in ["A", "A=", "A=Q", "LUp=A", "A=SL", "A=B,,B=A", "=A"] {
            #expect(ButtonMap(spec: bad) == nil, "\(bad)")
        }
    }

    @Test func writesOnlyTheButtonsThatChanged() throws {
        #expect(ButtonMap.swappedFaceButtons.spec == "A=B,B=A,X=Y,Y=X")
        var map = ButtonMap()
        map[.minus] = nil
        map[.up] = .up
        #expect(map.spec == "Minus=none")
        #expect(ButtonMap(spec: map.spec) == map)
        #expect(ButtonMap(spec: "A=A") == ButtonMap())
    }

    /// A Switch 2 controller's back buttons press nothing until named, and no button can press them.
    @Test func backButtonsPressOnlyWhatTheyAreGiven() throws {
        #expect(ButtonMap()[.gl] == nil && ButtonMap()[.gr] == nil)
        let map = try #require(ButtonMap(spec: "GL=ZL,gr=zr"))
        #expect(map[.gl] == .zl && map[.gr] == .zr)
        #expect(map.spec == "GL=ZL,GR=ZR")
        #expect(ButtonMap(spec: "GL=none") == ButtonMap())
        #expect(ButtonMap(spec: "A=GL") == nil)
        #expect(!SwitchButton.targets.contains(.gl))
    }
}
