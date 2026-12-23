import Testing
@testable import KlayboardCore

@MainActor
@Suite("Cursor engine")
struct CursorEngineTests {
    let engine = CursorEngine()

    @Test func backwardWordStopsAtWordStart() {
        let proxy = MockTextProxy("hello world")
        engine.moveBackwardByWord(proxy: proxy)
        #expect(proxy.cursor == 6)
    }

    @Test func backwardWordSkipsTrailingPunctuation() {
        let proxy = MockTextProxy("foo, bar.")
        engine.moveBackwardByWord(proxy: proxy)
        #expect(proxy.cursor == 5)
    }

    @Test func forwardWordStopsAtWordEnd() {
        let proxy = MockTextProxy("hello world", cursor: 0)
        engine.moveForwardByWord(proxy: proxy)
        #expect(proxy.cursor == 5)
        engine.moveForwardByWord(proxy: proxy)
        #expect(proxy.cursor == 11)
    }

    @Test func wordMovesAtTheEdgesDoNothing() {
        let start = MockTextProxy("abc", cursor: 0)
        engine.moveBackwardByWord(proxy: start)
        #expect(start.cursor == 0)
        let end = MockTextProxy("abc")
        engine.moveForwardByWord(proxy: end)
        #expect(end.cursor == 3)
    }

    @Test func deleteWordRemovesPreviousWord() {
        let proxy = MockTextProxy("hello world")
        engine.deleteBackwardWord(proxy: proxy)
        #expect(proxy.text == "hello ")
    }

    @Test func deleteToLineStartKeepsEarlierLines() {
        let proxy = MockTextProxy("first\nsecond line")
        #expect(engine.deleteToLineStart(proxy: proxy) == "second line")
        #expect(proxy.text == "first\n")
    }

    /// The returned text goes on the clipboard, so it has to be exactly
    /// what was deleted: nothing after the cursor, and emoji whole.
    @Test func deleteToLineStartReturnsOnlyWhatItDeleted() {
        let proxy = MockTextProxy("one\nhi 👩‍👩‍👧 there", cursor: 8)
        #expect(engine.deleteToLineStart(proxy: proxy) == "hi 👩‍👩‍👧")
        #expect(proxy.text == "one\n there")
    }

    /// At the start of a line it joins the line above, as on a Mac. The
    /// line break isn't worth copying.
    @Test func deleteToLineStartAtALineStartJoinsTheLineAbove() {
        let proxy = MockTextProxy("one\n")
        #expect(engine.deleteToLineStart(proxy: proxy) == "")
        #expect(proxy.text == "one")
    }

    // ── Fields that report only the current line ──
    // Each of these keys used to go dead at the edge of a line.

    private func lineOnlyProxy(cursor: Int? = nil) -> MockTextProxy {
        let proxy = MockTextProxy("one two\n\nthree four", cursor: cursor)
        proxy.reportsOnlyTheLine = true
        return proxy
    }

    @Test func wordForwardCrossesLineEnds() {
        let proxy = lineOnlyProxy(cursor: 0)
        for _ in 0..<6 { engine.moveForwardByWord(proxy: proxy) }
        #expect(proxy.cursor == proxy.text.count)
    }

    @Test func wordBackwardCrossesLineStarts() {
        let proxy = lineOnlyProxy()
        for _ in 0..<6 { engine.moveBackwardByWord(proxy: proxy) }
        #expect(proxy.cursor == 0)
    }

    @Test func deleteWordCrossesLineStarts() {
        let proxy = lineOnlyProxy()
        for _ in 0..<6 { engine.deleteBackwardWord(proxy: proxy) }
        #expect(proxy.text == "")
    }

    @Test func deleteToLineStartCrossesLineStarts() {
        let proxy = lineOnlyProxy()
        for _ in 0..<4 { engine.deleteToLineStart(proxy: proxy) }
        #expect(proxy.text == "")
    }

    // ── Selected text ──

    private func selecting(_ selected: String, after text: String) -> MockTextProxy {
        let proxy = MockTextProxy(text)
        proxy.selectedText = selected
        return proxy
    }

    @Test func deleteWordRemovesOnlyTheSelection() {
        let proxy = selecting("word", after: "keep this ")
        engine.deleteBackwardWord(proxy: proxy)
        #expect(proxy.text == "keep this ")
        #expect(proxy.selectedText == nil)
    }

    @Test func forwardDeleteRemovesOnlyTheSelection() {
        let proxy = MockTextProxy("ab", cursor: 1)
        proxy.selectedText = "word"
        engine.deleteForward(proxy: proxy)
        #expect(proxy.text == "ab")
        #expect(proxy.selectedText == nil)
    }

    @Test func toggleCaseChangesTheSelection() {
        let proxy = selecting("two words", after: "say ")
        #expect(engine.toggleCase(proxy: proxy))
        #expect(proxy.text == "say Two words")
    }

    /// A long selection may arrive cut short; replacing it could lose text.
    @Test func toggleCaseLeavesALongSelectionAlone() {
        let long = String(repeating: "a", count: 80)
        let proxy = selecting(long, after: "say ")
        #expect(!engine.toggleCase(proxy: proxy))
        #expect(proxy.text == "say ")
        #expect(proxy.selectedText == long)
    }

    @Test func shiftTabLeavesTheSelectionAlone() {
        let proxy = selecting("word", after: "    ")
        engine.shiftTab(proxy: proxy)
        #expect(proxy.text == "    ")
        #expect(proxy.selectedText == "word")
    }

    @Test func deleteToLineStartIncludesTheSelection() {
        let proxy = MockTextProxy("one\ntwo ")
        proxy.selectedText = "three"
        #expect(engine.deleteToLineStart(proxy: proxy) == "two three")
        #expect(proxy.text == "one\n")
        #expect(proxy.selectedText == nil)
    }

    @Test func deleteToLineStartWithoutNewlineClearsAll() {
        let proxy = MockTextProxy("only line")
        engine.deleteToLineStart(proxy: proxy)
        #expect(proxy.text == "")
    }

    @Test func toggleCaseCyclesLowerTitleUpper() {
        let proxy = MockTextProxy("say word")
        engine.toggleCase(proxy: proxy)
        #expect(proxy.text == "say Word")
        engine.toggleCase(proxy: proxy)
        #expect(proxy.text == "say WORD")
        engine.toggleCase(proxy: proxy)
        #expect(proxy.text == "say word")
    }

    @Test func toggleCaseKeepsTrailingPunctuation() {
        let proxy = MockTextProxy("word, ")
        engine.toggleCase(proxy: proxy)
        #expect(proxy.text == "Word, ")
        #expect(proxy.cursor == 6)
    }

    /// A one-letter word is the same in Title and UPPER case, so it
    /// alternates between the two cases.
    @Test func toggleCaseOnSingleLetter() {
        let proxy = MockTextProxy("a")
        engine.toggleCase(proxy: proxy)
        #expect(proxy.text == "A")
        engine.toggleCase(proxy: proxy)
        #expect(proxy.text == "a")
    }

    @Test func shiftTabRemovesOneHardTab() {
        let proxy = MockTextProxy("x\t\t")
        engine.shiftTab(proxy: proxy)
        #expect(proxy.text == "x\t")
    }

    @Test func shiftTabRemovesUpToFourSpaces() {
        let proxy = MockTextProxy("x      ")
        engine.shiftTab(proxy: proxy)
        #expect(proxy.text == "x  ")
    }

    @Test func forwardDeleteRemovesTheNextCharacter() {
        let proxy = MockTextProxy("abcd", cursor: 1)
        engine.deleteForward(proxy: proxy)
        #expect(proxy.text == "acd")
        #expect(proxy.cursor == 1)
    }

    @Test func forwardDeleteAtTheEndDoesNothing() {
        let proxy = MockTextProxy("abc")
        engine.deleteForward(proxy: proxy)
        #expect(proxy.text == "abc")
        #expect(proxy.cursor == 3)
    }
}

@Suite("Trackpad line moves")
struct LineNavigatorTests {
    /// A navigator with the cursor at the `|` in `text`.
    private func navigator(_ text: String) -> LineNavigator {
        let parts = text.components(separatedBy: "|")
        return LineNavigator(before: parts[0], after: parts[1])
    }

    @Test func upKeepsTheColumn() {
        var nav = navigator("hello\nwor|ld")
        // From column 3 of "world" to column 3 of "hello": back 3 + 1 + 2.
        #expect(nav.step(up: true).offset == -6)
        #expect(nav.cursor == 3)
    }

    @Test func downKeepsTheColumn() {
        var nav = navigator("he|llo\nworld")
        #expect(nav.step(up: false).offset == 6)
        #expect(nav.cursor == 8)
    }

    @Test func shortLineClampsThenTheColumnComesBack() {
        var nav = navigator("long line\nab\nlong li|ne")
        _ = nav.step(up: true).offset
        #expect(nav.cursor == 12)          // end of "ab"
        _ = nav.step(up: true).offset
        #expect(nav.cursor == 7)           // column 7 of "long line"
    }

    @Test func sidewaysMoveResetsTheColumn() {
        var nav = navigator("abcdef\nabcdef\nabc|def")
        _ = nav.step(up: true).offset       // column 3
        nav.movedSideways(by: -2)          // column 1
        _ = nav.step(up: true).offset
        #expect(nav.cursor == 1)
    }

    @Test func upFromTheFirstLineGoesToItsStart() {
        var nav = navigator("one li|ne")
        #expect(nav.step(up: true).offset == -6)
        #expect(nav.step(up: true).offset == 0)
    }

    /// Fields report the text after the cursor only to the end of its
    /// line, so moving down past it steps over the line break unseen.
    @Test func downPastTheKnownTextStepsIntoAnUnseenLine() {
        var nav = navigator("first\nse|cond")
        let step = nav.step(up: false)
        #expect(step == .intoUnseenLine(UnseenLineStep(offset: 5, column: 2, textAtLineEnd: "first\nsecond")))
        #expect(!nav.isInStep)
    }

    @Test func aResumedNavigatorKeepsItsColumn() {
        var nav = LineNavigator(before: "long line\n", after: "ab\nlong line", preferredColumn: 7)
        #expect(nav.step(up: false).offset == 10)   // column 7 of the last line
    }

    @Test func windowsLineBreaksCountAsOneCharacter() {
        var nav = navigator("ab\r\ncd|")
        #expect(nav.step(up: true).offset == -3)
    }

    @Test func emptyLinesAreStepsToo() {
        var nav = navigator("abc\n\nab|c")
        #expect(nav.step(up: true).offset == -3)   // onto the empty line
        #expect(nav.step(up: true).offset == -2)   // column 2 of "abc"
    }

    @Test func leavingTheKnownTextStopsLineMoves() {
        var nav = navigator("ab|")
        nav.movedSideways(by: 5)
        #expect(!nav.isInStep)
        #expect(nav.step(up: true).offset == 0)
    }
}

extension LineNavigator.Step {
    /// The offset of a step the copy covers; nil for an unseen line.
    var offset: Int? {
        if case .move(let offset) = self { return offset }
        return nil
    }
}

@Suite("Moving into an unseen line")
struct UnseenLineStepTests {
    private let step = UnseenLineStep(offset: 4, column: 3, textAtLineEnd: "hello")

    @Test func aLineBreakBeforeTheCursorMeansItCrossed() {
        #expect(step.hasCrossed(before: "hello\n"))
        #expect(!step.hasCrossed(before: "hello"))
    }

    @Test func theColumnIsClampedToTheNewLine() {
        #expect(step.columnOffset(after: "world") == 3)
        #expect(step.columnOffset(after: "ab") == 2)
        #expect(step.columnOffset(after: "ab\nmore") == 2)
        #expect(step.columnOffset(after: "") == 0)
    }

    /// At the end of the document the step stops at the line end, which
    /// is where a Mac puts the cursor too.
    @Test func theLastLineKeepsTheCursorAtItsEnd() {
        #expect(step.correction(before: "say hello") == 0)
    }

    /// A field that reported nothing after the cursor may have had more
    /// of the line there; a step into it is undone.
    @Test func aStepIntoTheLineIsUndone() {
        #expect(step.correction(before: "hellox") == -1)
    }
}
