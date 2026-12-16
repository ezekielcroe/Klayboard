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
        engine.deleteToLineStart(proxy: proxy)
        #expect(proxy.text == "first\n")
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
        #expect(nav.lineOffset(up: true) == -6)
        #expect(nav.cursor == 3)
    }

    @Test func downKeepsTheColumn() {
        var nav = navigator("he|llo\nworld")
        #expect(nav.lineOffset(up: false) == 6)
        #expect(nav.cursor == 8)
    }

    @Test func shortLineClampsThenTheColumnComesBack() {
        var nav = navigator("long line\nab\nlong li|ne")
        _ = nav.lineOffset(up: true)
        #expect(nav.cursor == 12)          // end of "ab"
        _ = nav.lineOffset(up: true)
        #expect(nav.cursor == 7)           // column 7 of "long line"
    }

    @Test func sidewaysMoveResetsTheColumn() {
        var nav = navigator("abcdef\nabcdef\nabc|def")
        _ = nav.lineOffset(up: true)       // column 3
        nav.movedSideways(by: -2)          // column 1
        _ = nav.lineOffset(up: true)
        #expect(nav.cursor == 1)
    }

    @Test func upFromTheFirstLineGoesToItsStart() {
        var nav = navigator("one li|ne")
        #expect(nav.lineOffset(up: true) == -6)
        #expect(nav.lineOffset(up: true) == 0)
    }

    @Test func downFromTheLastLineGoesToItsEnd() {
        var nav = navigator("one li|ne")
        #expect(nav.lineOffset(up: false) == 2)
        #expect(nav.lineOffset(up: false) == 0)
    }

    @Test func windowsLineBreaksCountAsOneCharacter() {
        var nav = navigator("ab\r\ncd|")
        #expect(nav.lineOffset(up: true) == -3)
    }

    @Test func emptyLinesAreStepsToo() {
        var nav = navigator("abc\n\nab|c")
        #expect(nav.lineOffset(up: true) == -3)   // onto the empty line
        #expect(nav.lineOffset(up: true) == -2)   // column 2 of "abc"
    }

    @Test func leavingTheKnownTextStopsLineMoves() {
        var nav = navigator("ab|")
        nav.movedSideways(by: 5)
        #expect(!nav.isInStep)
        #expect(nav.lineOffset(up: true) == 0)
    }
}
