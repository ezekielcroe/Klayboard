import Testing
import CoreGraphics
@testable import KlayboardCore

@Suite("Swipe up for the other case")
struct CaseSwipeTests {

    @Test func swipeUpGivesCapitalWithShiftOff() {
        let (text, next) = ShiftState.off.swipeUp("q")
        #expect(text == "Q")
        #expect(next == .off)
    }

    @Test func swipeUpUsesUpOneShotShift() {
        let (text, next) = ShiftState.shifted.swipeUp("q")
        #expect(text == "Q")
        #expect(next == .off)
    }

    @Test func swipeUpGivesLowercaseUnderCapsLock() {
        let (text, next) = ShiftState.capsLock.swipeUp("q")
        #expect(text == "q")
        #expect(next == .capsLock)
    }

    @Test func tapRulesAreUnchanged() {
        #expect(ShiftState.off.tap("q") == ("q", .off))
        #expect(ShiftState.shifted.tap("q") == ("Q", .off))
        #expect(ShiftState.capsLock.tap("q") == ("Q", .capsLock))
    }

    @Test func onlyLetterKeysSwipeForCase() {
        let layout = BaseLayouts.layout(for: .standard, rowMode: .sixRows)
        let keys = Dictionary(uniqueKeysWithValues: layout.rows.flatMap(\.keys).map { ($0.id, $0) })
        #expect(keys["q"]?.caseSwipeLetter == "q")
        #expect(keys["m"]?.caseSwipeLetter == "m")
        #expect(keys["1"]?.caseSwipeLetter == nil)
        #expect(keys["shift"]?.caseSwipeLetter == nil)
        #expect(keys["space"]?.caseSwipeLetter == nil)   // keeps swipe-up dismiss
        #expect(keys["tab"]?.caseSwipeLetter == nil)
    }

    @Test func explicitSwipeUpActionWins() {
        let key = KeyDefinition(id: "x", label: "x", action: .character("x"),
                                swipeUpAction: .dismissKeyboard)
        #expect(key.caseSwipeLetter == nil)
    }

    /// What the popup slides to must be what the swipe types.
    @Test func swipesReportTheTextTheyType() {
        let q = KeyDefinition(id: "q", label: "q", action: .character("q"), altAction: .character("{"))
        #expect(q.textTyped(bySwipingUp: false, shiftState: .off) == "{")
        #expect(q.textTyped(bySwipingUp: true, shiftState: .off) == "Q")
        #expect(q.textTyped(bySwipingUp: true, shiftState: .capsLock) == "q")

        let accent = KeyDefinition(id: "e", label: "e", action: .character("e"), altAction: .character("é"))
        #expect(accent.textTyped(bySwipingUp: false, shiftState: .shifted) == "É")
    }

    @Test func swipesThatTypeNothingReportNoText() {
        let one = KeyDefinition(id: "1", label: "1", action: .character("1"))
        #expect(one.textTyped(bySwipingUp: false, shiftState: .off) == nil)
        #expect(one.textTyped(bySwipingUp: true, shiftState: .off) == nil)

        let tab = KeyDefinition(id: "tab", label: "TAB", action: .character("\t"), altAction: .shiftTab, style: .utility)
        #expect(tab.textTyped(bySwipingUp: false, shiftState: .off) == nil)
        #expect(tab.textTyped(bySwipingUp: true, shiftState: .off) == nil)
    }
}

@Suite("Word-end prior")
struct WordEndTests {

    @Test func classifiesTextBeforeCursor() {
        #expect(WordEndContext(textBefore: "the", reachesFieldStart: false) == .word(lastTwo: "he", length: 3))
        #expect(WordEndContext(textBefore: " of", reachesFieldStart: false) == .word(lastTwo: "of", length: 2))
        #expect(WordEndContext(textBefore: " Th", reachesFieldStart: false) == .word(lastTwo: "th", length: 2))
        #expect(WordEndContext(textBefore: "of", reachesFieldStart: true) == .word(lastTwo: "of", length: 2))
        #expect(WordEndContext(textBefore: "a", reachesFieldStart: true) == .word(lastTwo: "a", length: 1))
        #expect(WordEndContext(textBefore: "hi ", reachesFieldStart: false) == .wordStart)
        #expect(WordEndContext(textBefore: "", reachesFieldStart: true) == .wordStart)
        #expect(WordEndContext(textBefore: "end.", reachesFieldStart: false) == .afterPunctuation)
        #expect(WordEndContext(textBefore: "x,", reachesFieldStart: false) == .afterPunctuation)
    }

    @Test func unknownWhenWordLengthCantBeKnown() {
        // Two letters, nothing known before them: could be "of" or "roof".
        #expect(WordEndContext(textBefore: "of", reachesFieldStart: false) == .unknown)
        #expect(WordEndContext(textBefore: "", reachesFieldStart: false) == .unknown)
        #expect(WordEndContext(textBefore: "a3", reachesFieldStart: false) == .unknown)
        #expect(WordEndContext(textBefore: "don'", reachesFieldStart: false) == .unknown)
        // A contraction's tail ("n't", "'s") is not a one-letter word.
        #expect(WordEndContext(textBefore: "on't", reachesFieldStart: false) == .unknown)
        #expect(WordEndContext(textBefore: "it\u{2019}s", reachesFieldStart: false) == .unknown)
        #expect(WordEndContext(textBefore: "e'll", reachesFieldStart: false) == .unknown)
    }

    @Test func tableHasOneEntryPerLetterPair() {
        #expect(WordEndTable.length1.count == 26)
        #expect(WordEndTable.length2.count == 26 && WordEndTable.length2.allSatisfy { $0.count == 26 })
        #expect(WordEndTable.length3Plus.count == 26 && WordEndTable.length3Plus.allSatisfy { $0.count == 26 })
        let all = WordEndTable.length1 + WordEndTable.length2.flatMap { $0 } + WordEndTable.length3Plus.flatMap { $0 }
        #expect(all.allSatisfy { $0 >= 0.01 && $0 <= 0.95 })
    }

    @Test func finishedWordsEndMoreOftenThanPrefixes() {
        func p(_ text: String) -> CGFloat {
            BigramModel.wordEndProbability(WordEndContext(textBefore: " " + text, reachesFieldStart: false)) ?? -1
        }
        #expect(p("the") > 0.5)
        #expect(p("of") > 0.5)
        #expect(p("th") < 0.05)
        #expect(p("the") > p("th"))
        #expect(BigramModel.wordEndProbability(.unknown) == nil)
    }

    @Test func spaceOddsFollowTheWord() {
        let model = BigramModel()
        let afterThe = TypingContext(textBefore: " the", reachesFieldStart: false)
        let afterCa = TypingContext(textBefore: " ca", reachesFieldStart: false)
        #expect(model.spaceLogOdds(over: "n", context: afterThe) > 2)
        #expect(model.spaceLogOdds(over: "n", context: afterCa) < 0)
        #expect(model.spaceLogOdds(over: "n", context: .none) == 0)
        #expect(model.spaceLogOdds(over: "3", context: afterThe) == 0)
    }

    @Test func codingLayoutTurnsPriorsDown() {
        #expect(LanguagePriorWeights.for(.coding).wordEnd == 0)
        #expect(LanguagePriorWeights.for(.coding).bigram < LanguagePriorWeights.for(.standard).bigram)
        #expect(LanguagePriorWeights.for(.standard) == .prose)
        #expect(LanguagePriorWeights.for(.markdown) == .prose)
    }
}

@Suite("Space and return reach into the letters")
struct LowerKeyReachTests {

    // A 44pt letter row at y 0…44, a 6pt gap, the space row at 50…94.
    // The letter's cell ends (and the space's begins) mid-gap, at 47.
    let model = TouchModel()

    func wins(depth: CGFloat, odds: CGFloat = 0, undershoot: CGFloat = TouchModel.spaceUndershoot) -> Bool {
        model.lowerKeyWins(touchY: 47 - depth,
                           letterCenterY: 22, letterHeight: 44,
                           lowerCenterY: 72, lowerCellTop: 47,
                           undershoot: undershoot, languageLogOdds: odds)
    }

    @Test func neutralReachCoversTheGap() {
        #expect(wins(depth: 2))
        #expect(!wins(depth: 4))
    }

    @Test func likelyWordEndReachesFurther() {
        #expect(!wins(depth: 6))
        #expect(wins(depth: 6, odds: 3))
    }

    @Test func unlikelyWordEndKeepsTheLetter() {
        #expect(!wins(depth: 1, odds: -3))
    }

    @Test func reachIsCapped() {
        // 0.22 × 44 = 9.68pt, however sure the prior is.
        #expect(wins(depth: 9.5, odds: 20))
        #expect(!wins(depth: 10, odds: 20))
    }

    @Test func returnReachesLessThanSpace() {
        #expect(wins(depth: 0.5, undershoot: TouchModel.returnUndershoot))
        #expect(!wins(depth: 2, undershoot: TouchModel.returnUndershoot))
    }
}
