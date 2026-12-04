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
}
