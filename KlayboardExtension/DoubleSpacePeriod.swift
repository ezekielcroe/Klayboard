// DoubleSpacePeriod.swift
// When two quick spaces become ". ".

import Foundation

enum DoubleSpacePeriod {
    /// The second space must follow the first within this time.
    static let window: TimeInterval = 0.8

    /// Characters a sentence can end on before the period: closing
    /// brackets and quotes, as in `(see above)` or `he said "no"`.
    private static let closers: Set<Character> = [")", "]", "}", "\"", "'", "\u{201D}", "\u{2019}", "\u{00BB}"]

    /// Whether a space typed now should turn the previous space into ". ".
    ///
    /// - Parameters:
    ///   - textBefore: the text before the cursor as it is now, ending with
    ///     the first space. Read from the document (through the keyboard's
    ///     re-synced context), so it works after a backspace, a cursor move
    ///     or in text the keyboard didn't type itself.
    ///   - secondsSinceLastSpace: time since the previous space key tap.
    static func applies(textBefore: String, secondsSinceLastSpace: TimeInterval) -> Bool {
        guard secondsSinceLastSpace < window else { return false }
        let tail = Array(textBefore.suffix(2))
        guard tail.count == 2, tail[1] == " " else { return false }
        let prev = tail[0]
        return prev.isLetter || prev.isNumber || closers.contains(prev)
    }
}
