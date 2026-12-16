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
        #expect(relabelled.rows.flatMap(\.keys).count == standard.rows.flatMap(\.keys).count)
    }

    @Test func userRelabelBeatsTheFieldLabel() {
        let override = UserOverride(targetKeyID: "return", newLabel: "⏎", newAction: .returnKey)
        let layout = BaseLayouts.relabellingReturn(BaseLayouts.layout(for: .standard, rowMode: .sixRows), to: "Send")
            .applying(overrides: [override])
        #expect(layout.rows.flatMap(\.keys).first { $0.id == "return" }?.label == "⏎")
    }

    /// The number pad is a layer of its own, reached by swiping down on
    /// the key that opens Symbols, from every layout.
    @Test(arguments: [LayoutID.standard, .coding, .markdown])
    func swipeDownOnTheSymbolsKeyOpensTheNumberPad(id: LayoutID) {
        let key = BaseLayouts.layout(for: id, rowMode: .sixRows).rows.flatMap(\.keys).first { $0.id == "symbols" }
        #expect(key?.action == .switchLayout(.symbols))
        #expect(key?.altAction == .switchLayout(.numpad))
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
