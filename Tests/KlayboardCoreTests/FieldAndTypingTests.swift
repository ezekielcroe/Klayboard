import Testing
import UIKit
@testable import KlayboardCore

@Suite("Double-space period")
struct DoubleSpacePeriodTests {

    @Test func afterAWord() {
        #expect(DoubleSpacePeriod.applies(textBefore: "hello ", secondsSinceLastSpace: 0.2))
    }

    @Test func afterADigitOrClosingBracketOrQuote() {
        #expect(DoubleSpacePeriod.applies(textBefore: "at 5 ", secondsSinceLastSpace: 0.2))
        #expect(DoubleSpacePeriod.applies(textBefore: "(see above) ", secondsSinceLastSpace: 0.2))
        #expect(DoubleSpacePeriod.applies(textBefore: "said \u{201C}no\u{201D} ", secondsSinceLastSpace: 0.2))
    }

    /// Only the text before the cursor decides, so it works when the word
    /// was typed earlier, before a backspace or in another session.
    @Test func doesNotNeedTheWordToHaveBeenTypedJustNow() {
        #expect(DoubleSpacePeriod.applies(textBefore: "o ", secondsSinceLastSpace: 0.3))
    }

    @Test func notAfterPunctuationOrAnotherSpace() {
        #expect(!DoubleSpacePeriod.applies(textBefore: "end. ", secondsSinceLastSpace: 0.2))
        #expect(!DoubleSpacePeriod.applies(textBefore: "list, ", secondsSinceLastSpace: 0.2))
        #expect(!DoubleSpacePeriod.applies(textBefore: "word  ", secondsSinceLastSpace: 0.2))
    }

    @Test func notWithoutASpaceOrAtTheFieldStart() {
        #expect(!DoubleSpacePeriod.applies(textBefore: "word", secondsSinceLastSpace: 0.2))
        #expect(!DoubleSpacePeriod.applies(textBefore: " ", secondsSinceLastSpace: 0.2))
        #expect(!DoubleSpacePeriod.applies(textBefore: "", secondsSinceLastSpace: 0.2))
    }

    @Test func notWhenTheSpacesAreFarApart() {
        #expect(!DoubleSpacePeriod.applies(textBefore: "hello ", secondsSinceLastSpace: DoubleSpacePeriod.window + 0.1))
    }
}

@Suite("Reading the text field")
struct FieldTraitsTests {
    private func traits(_ type: UIKeyboardType = .default,
                        returnKey: UIReturnKeyType = .default,
                        content: UITextContentType? = nil,
                        appearance: UIKeyboardAppearance = .default) -> FieldTraits {
        FieldTraits(keyboardType: type, returnKeyType: returnKey,
                    textContentType: content, keyboardAppearance: appearance)
    }

    @Test(arguments: [UIKeyboardType.numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad])
    func keypadFieldsWantTheNumberPad(type: UIKeyboardType) {
        #expect(traits(type).wantsNumberPad)
    }

    @Test(arguments: [UIKeyboardType.default, .emailAddress, .URL, .numbersAndPunctuation, .twitter])
    func otherFieldsKeepTheLetters(type: UIKeyboardType) {
        #expect(!traits(type).wantsNumberPad)
    }

    @Test func oneTimeCodeFieldsWantTheNumberPad() {
        #expect(traits(content: .oneTimeCode).wantsNumberPad)
    }

    @Test func returnLabelsFollowTheField() {
        #expect(traits(returnKey: .send).returnLabel == "Send")
        #expect(traits(returnKey: .search).returnLabel == "Search")
        #expect(traits(returnKey: .google).returnLabel == "Search")
        #expect(traits(returnKey: .go).returnLabel == "Go")
        #expect(traits(returnKey: .next).returnLabel == "Next")
        #expect(traits(returnKey: .done).returnLabel == "Done")
        #expect(traits(returnKey: .default).returnLabel == nil)
    }

    @Test func themes() {
        #expect(KeyboardTheme.automatic.interfaceStyle(fieldPrefersDark: false) == .unspecified)
        #expect(KeyboardTheme.automatic.interfaceStyle(fieldPrefersDark: true) == .dark)
        #expect(KeyboardTheme.light.interfaceStyle(fieldPrefersDark: true) == .light)
        #expect(KeyboardTheme.dark.interfaceStyle(fieldPrefersDark: false) == .dark)
        #expect(traits(appearance: .dark).prefersDark)
    }
}

@Suite("Number pad and return key")
struct NumberPadLayoutTests {
    private let numpad = BaseLayouts.layout(for: .numpad, rowMode: .sixRows)
    private var keys: [KeyDefinition] { numpad.rows.flatMap(\.keys) }

    @Test func hasEveryDigitAndOperator() {
        let typed = Set(keys.compactMap { key -> String? in
            if case .character(let c) = key.action { return c }
            return nil
        })
        for c in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "+", "-", "*", "/", "=", ".", ",", "(", ")"] {
            #expect(typed.contains(c), "missing \(c)")
        }
        #expect(keys.contains { $0.action == .backspace })
        #expect(keys.contains { $0.action == .returnKey })
    }

    @Test func digitsKeepTheSchemesSwipeDownSymbols() {
        let three = keys.first { $0.id == "3" }
        #expect(three?.altAction == .character("#"))
    }

    @Test func abcGoesBackToLetters() {
        #expect(keys.first { $0.id == "abc" }?.action == .switchLayout(.standard))
    }

    @Test func returnRelabelKeepsTheAction() {
        let standard = BaseLayouts.layout(for: .coding, rowMode: .sixRows)
        let relabelled = BaseLayouts.relabellingReturn(standard, to: "Send")
        let ret = relabelled.rows.flatMap(\.keys).first { $0.id == "return" }
        #expect(ret?.label == "Send")
        #expect(ret?.action == .returnKey)
        #expect(ret?.style == .action)
        #expect(relabelled.rows.flatMap(\.keys).count == standard.rows.flatMap(\.keys).count)
    }

    @Test func userRelabelBeatsTheFieldLabel() {
        let override = UserOverride(targetKeyID: "return", newLabel: "⏎", newAction: .returnKey)
        let layout = BaseLayouts.relabellingReturn(BaseLayouts.layout(for: .standard, rowMode: .sixRows), to: "Send")
            .applying(overrides: [override])
        #expect(layout.rows.flatMap(\.keys).first { $0.id == "return" }?.label == "⏎")
    }

    /// Remapped to type a character, the key no longer performs the
    /// field's action, so it loses the accent.
    @Test func aRemappedReturnKeyIsNotAnActionKey() {
        let override = UserOverride(targetKeyID: "return", newLabel: "!", newAction: .character("!"))
        let layout = BaseLayouts.relabellingReturn(BaseLayouts.layout(for: .standard, rowMode: .sixRows), to: "Send")
            .applying(overrides: [override])
        #expect(layout.rows.flatMap(\.keys).first { $0.id == "return" }?.style == .modifier)
    }

    /// Operators are shaded apart from the digits but still take part in
    /// touch targeting like any character key.
    @Test func operatorsAreShadedAndDigitsAreNot() {
        let styles = Dictionary(uniqueKeysWithValues: keys.map { ($0.id, $0.style) })
        for id in ["plus", "minus", "star", "slash", "lparen", "rparen", "eq"] {
            #expect(styles[id] == .operation)
        }
        for id in ["0", "1", "5", "9", "comma", "period"] {
            #expect(styles[id] == .standard)
        }
        #expect(KeyStyle.operation.typesCharacters && KeyStyle.standard.typesCharacters)
        #expect(!KeyStyle.action.typesCharacters && !KeyStyle.modifier.typesCharacters)
    }

    /// Tapping 123 opens the number pad on every letters layout; swiping
    /// down on it opens Symbols.
    @Test(arguments: [LayoutID.standard, .coding, .markdown])
    func tapOn123OpensTheNumberPadAndSwipeOpensSymbols(id: LayoutID) {
        let key = BaseLayouts.layout(for: id, rowMode: .sixRows).rows.flatMap(\.keys).first { $0.id == "symbols" }
        #expect(key?.label == "123")
        #expect(key?.action == .switchLayout(.numpad))
        #expect(key?.altAction == .switchLayout(.symbols))
        #expect(key?.accessibilityName == "number pad")
    }

    @Test func symbolsAndNumberPadSwipeToEachOther() {
        let symbolsABC = BaseLayouts.layout(for: .symbols, rowMode: .sixRows).rows.flatMap(\.keys).first { $0.id == "abc" }
        #expect(symbolsABC?.altAction == .switchLayout(.numpad))
        #expect(keys.first { $0.id == "abc" }?.altAction == .switchLayout(.symbols))
    }

    @Test func settingsOnlyOffersLetterLayoutsAsDefault() {
        #expect(LayoutID.defaultChoices == [.standard, .coding, .markdown])
    }
}

@Suite("Tools row")
struct ToolsRowTests {
    @Test(arguments: [LayoutID.standard, .coding, .symbols])
    func swipeUpOnDeleteWordDeletesForward(id: LayoutID) {
        let key = BaseLayouts.layout(for: id, rowMode: .sixRows).rows.flatMap(\.keys).first { $0.id == "delWord" }
        #expect(key?.swipeUpAction == .forwardDelete)
        #expect(key?.caseSwipeLetter == nil)
    }

    @Test(arguments: LayoutID.allCases)
    func everySpaceBarDismissesOnSwipeUp(id: LayoutID) {
        let space = BaseLayouts.layout(for: id, rowMode: .sixRows).rows.flatMap(\.keys).first { $0.id == "space" }
        #expect(space?.swipeUpAction == .dismissKeyboard)
    }
}

@Suite("Trackpad movement")
struct TrackpadMotionTests {
    @Test func sidewaysTravelMovesByCharacters() {
        var motion = TrackpadMotion(originY: 0)
        let steps = motion.move(dx: TrackpadMotion.pointsPerCharacter * 3 + 1, dy: 0)
        #expect(steps.characters == 3)
        #expect(steps.lines == 0)
    }

    @Test func upwardTravelMovesByLines() {
        var motion = TrackpadMotion(originY: 0)
        let steps = motion.move(dx: 0, dy: -TrackpadMotion.pointsPerLine * 2)
        #expect(steps.lines == -2)
    }

    /// Small movements that wobble sideways must not eat vertical progress
    /// (the reason the old trackpad felt slow going up).
    @Test func jitterDoesNotSlowVerticalMovement() {
        var motion = TrackpadMotion(originY: 0)
        var lines = 0
        for i in 0..<16 {
            // 2pt up per event with a 3pt sideways wobble back and forth.
            lines += motion.move(dx: i.isMultiple(of: 2) ? 3 : -3, dy: -2).lines
        }
        #expect(lines == -2)
    }

    @Test func verticalDragDoesNotDriftSideways() {
        var motion = TrackpadMotion(originY: 0)
        var characters = 0
        for _ in 0..<20 {
            // Up a line in total every 4 events, drifting 2pt right each time.
            characters += motion.move(dx: 2, dy: -TrackpadMotion.pointsPerLine / 4).characters
        }
        #expect(characters == 0)
    }

    @Test func holdingBelowTheStartRepeatsDownward() {
        let motion = TrackpadMotion(originY: 100)
        #expect(motion.downRepeatInterval(atY: 100) == nil)
        #expect(motion.downRepeatInterval(atY: 60) == nil)
        #expect(motion.downRepeatInterval(atY: 100 + TrackpadMotion.downZone) == TrackpadMotion.downRepeatInterval)
        #expect(motion.downRepeatInterval(atY: 100 + TrackpadMotion.fastDownZone) == TrackpadMotion.fastDownRepeatInterval)
    }
}
