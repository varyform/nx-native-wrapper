import Testing

@testable import NXPlayKit

struct GameGridKeysTests {
    // Games: a b c / d e (two rows of three, the last short); Not Extracted: f g h / i
    let sections = [["a", "b", "c", "d", "e"], ["f", "g", "h", "i"]]

    func step(_ from: String?, _ arrow: GameGrid.Arrow) -> String? {
        GameGrid.step(from: from, arrow, sections: sections, columns: 3)
    }

    @Test func nothingSelectedPicksTheFirstCard() {
        #expect(step(nil, .down) == "a")
        #expect(step("gone", .right) == "a")
    }

    @Test func leftAndRightGoThroughEveryCardInOrder() {
        #expect(step("c", .right) == "d")
        #expect(step("e", .right) == "f")
        #expect(step("f", .left) == "e")
        #expect(step("a", .left) == "a")
        #expect(step("i", .right) == "i")
    }

    @Test func upAndDownKeepTheColumn() {
        #expect(step("b", .down) == "e")
        #expect(step("e", .up) == "b")
        // the short row's gap: its last card
        #expect(step("c", .down) == "e")
        // past a section's edge, the same column of the next one, or the previous one's last row
        #expect(step("e", .down) == "g")
        #expect(step("d", .down) == "f")
        #expect(step("h", .up) == "e")
        #expect(step("g", .up) == "e")
        #expect(step("f", .up) == "d")
        #expect(step("b", .up) == "b")
        #expect(step("i", .down) == "i")
    }

    @Test func anEmptySectionIsSkipped() {
        #expect(GameGrid.step(from: "b", .down, sections: [[], ["a", "b"], []], columns: 4) == "b")
        #expect(GameGrid.step(from: "a", .down, sections: [["a"], [], ["x"]], columns: 4) == "x")
    }

    @Test func theColumnsMatchTheAdaptiveGrid() {
        #expect(GameGrid.columnCount(width: 100) == 1)
        #expect(GameGrid.columnCount(width: 180) == 1)
        #expect(GameGrid.columnCount(width: 364) == 2)
        #expect(GameGrid.columnCount(width: 363) == 1)
    }
}
