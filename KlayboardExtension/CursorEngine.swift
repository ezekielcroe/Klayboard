// CursorEngine.swift
// Word-level cursor movement, word deletion, line deletion, and case toggling.
// All operations go through UITextDocumentProxy — the only text access iOS allows.

import UIKit

final class CursorEngine {

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Word Boundaries
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Characters that constitute word boundaries.
    private let wordBreaks: CharacterSet = {
        var set = CharacterSet.whitespacesAndNewlines
        set.formUnion(.punctuationCharacters)
        set.formUnion(CharacterSet(charactersIn: "(){}[]<>\"'`"))
        return set
    }()

    /// Returns the number of characters from the cursor to the previous word start.
    /// Returns 0 if there's no text before the cursor.
    private func distanceToPreviousWordBoundary(proxy: UITextDocumentProxy) -> Int {
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else { return 0 }

        let chars = Array(before)
        var i = chars.count - 1

        // Skip trailing whitespace/punctuation
        while i >= 0, isWordBreak(chars[i]) { i -= 1 }
        // Skip the word body
        while i >= 0, !isWordBreak(chars[i]) { i -= 1 }

        return chars.count - (i + 1)
    }

    /// Returns the number of characters from the cursor to the next word end.
    private func distanceToNextWordBoundary(proxy: UITextDocumentProxy) -> Int {
        guard let after = proxy.documentContextAfterInput, !after.isEmpty else { return 0 }

        let chars = Array(after)
        var i = 0

        // Skip leading whitespace/punctuation
        while i < chars.count, isWordBreak(chars[i]) { i += 1 }
        // Skip the word body
        while i < chars.count, !isWordBreak(chars[i]) { i += 1 }

        return i
    }

    private func isWordBreak(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first else { return true }
        return wordBreaks.contains(scalar)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Cursor Movement
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func moveBackwardByWord(proxy: UITextDocumentProxy) {
        let dist = distanceToPreviousWordBoundary(proxy: proxy)
        guard dist > 0 else { return }
        proxy.adjustTextPosition(byCharacterOffset: -dist)
    }

    func moveForwardByWord(proxy: UITextDocumentProxy) {
        let dist = distanceToNextWordBoundary(proxy: proxy)
        guard dist > 0 else { return }
        proxy.adjustTextPosition(byCharacterOffset: dist)
    }
    
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Indentation
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Reads backwards from the cursor. Removes 1 tab character, or up to 4 spaces.
    func shiftTab(proxy: UITextDocumentProxy) {
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else { return }
        
        // 1. If it's a hard tab, delete one character
        if before.hasSuffix("\t") {
            proxy.deleteBackward()
            return
        }
        
        // 2. If it's soft spaces, delete up to 4, stopping if we hit a non-space
        var spacesToDelete = 0
        for char in before.reversed() {
            if char == " " && spacesToDelete < 4 {
                spacesToDelete += 1
            } else {
                break
            }
        }
        
        for _ in 0..<spacesToDelete {
            proxy.deleteBackward()
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Deletion
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Deletes the previous word (equivalent to Opt+Backspace on macOS).
    func deleteBackwardWord(proxy: UITextDocumentProxy) {
        let dist = distanceToPreviousWordBoundary(proxy: proxy)
        guard dist > 0 else { return }
        for _ in 0..<dist {
            proxy.deleteBackward()
        }
    }

    /// Deletes the character after the cursor. The keyboard API can only
    /// delete backwards, so the cursor steps over the character first.
    /// Offsets count Characters, as the word moves do.
    func deleteForward(proxy: UITextDocumentProxy) {
        guard let after = proxy.documentContextAfterInput, !after.isEmpty else { return }
        proxy.adjustTextPosition(byCharacterOffset: 1)
        proxy.deleteBackward()
    }

    /// Deletes everything from cursor to the beginning of the current line.
    func deleteToLineStart(proxy: UITextDocumentProxy) {
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else { return }

        // Find the last newline — delete up to that point (or all if no newline)
        if let nlRange = before.range(of: "\n", options: .backwards) {
            let afterNewline = before[nlRange.upperBound...]
            let count = afterNewline.count
            for _ in 0..<count {
                proxy.deleteBackward()
            }
        } else {
            // No newline found — delete everything before cursor
            // documentContextBeforeInput may be truncated; delete what we have
            for _ in 0..<before.count {
                proxy.deleteBackward()
            }
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Case Toggle
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Reads the previous word, cycles its case (lower → Upper → UPPER → lower),
    /// then replaces it in-place.
    func toggleCase(proxy: UITextDocumentProxy) {
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else { return }

        // Extract the last word
        let chars = Array(before)
        var end = chars.count - 1

        // Skip trailing whitespace
        while end >= 0, isWordBreak(chars[end]) { end -= 1 }
        guard end >= 0 else { return }

        var start = end
        while start > 0, !isWordBreak(chars[start - 1]) { start -= 1 }

        let wordChars = chars[start...end]
        let word = String(wordChars)
        guard !word.isEmpty else { return }

        // Determine next case
        let title = word.prefix(1).uppercased() + word.dropFirst().lowercased()
        let toggled: String
        if word == word.lowercased() {
            // lower → Title Case
            toggled = title
        } else if word == title && word != word.uppercased() {
            // Title → UPPER. A one-letter word ("A") is both Title and
            // UPPER, so it skips this step and goes straight back to lower.
            toggled = word.uppercased()
        } else {
            // UPPER or mixed → lower
            toggled = word.lowercased()
        }

        // Capture any trailing punctuation/whitespace between word end and cursor
        let trailing = (end + 1 < chars.count) ? String(chars[(end + 1)...]) : ""

        // Delete from word start to cursor (word + trailing)
        let deleteCount = chars.count - start
        for _ in 0..<deleteCount {
            proxy.deleteBackward()
        }
        // Re-insert toggled word + original trailing characters
        proxy.insertText(toggled + trailing)
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Line Navigation
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// Moves the cursor up and down lines for the space bar trackpad.
///
/// The keyboard can't see how the host wraps text, so a "line" is the
/// text between line breaks. Moving up from the first line goes to its
/// start, as on a Mac.
///
/// It works on a copy of the text around the cursor, taken when the
/// trackpad starts and kept in step with every move. The document proxy's
/// own copy can lag a quick run of moves, so it is read only once.
///
/// Fields report the text after the cursor only to the end of its line,
/// so the copy rarely shows the line below. Moving down past the copy
/// becomes an `UnseenLineStep` for the keyboard to carry out.
struct LineNavigator {
    enum Step: Equatable {
        /// Move by this offset; the copy covers it.
        case move(Int)
        /// The next line lies past the copy.
        case intoUnseenLine(UnseenLineStep)
    }

    private let text: [Character]
    private(set) var cursor: Int
    /// The column vertical moves aim for. Kept across a run of vertical
    /// moves, so passing a short line doesn't pull the cursor left for
    /// good; a sideways move resets it.
    private var preferredColumn: Int?
    /// False once a sideways move left the known text: the copy no
    /// longer says where the cursor is.
    private(set) var isInStep = true

    init(before: String, after: String, preferredColumn: Int? = nil) {
        let b = Array(before)
        text = b + Array(after)
        cursor = b.count
        self.preferredColumn = preferredColumn
    }

    /// Records a sideways move the trackpad has already sent.
    mutating func movedSideways(by offset: Int) {
        cursor += offset
        preferredColumn = nil
        if cursor < 0 || cursor > text.count { isInStep = false }
    }

    /// One line up (or down), applied to the copy. `.move(0)` when there
    /// is nowhere to go. After `.intoUnseenLine` the copy is out of step:
    /// make a new navigator once the field reports the new line.
    mutating func step(up: Bool) -> Step {
        guard isInStep else { return .move(0) }
        let lineStart = startOfLine(endingAt: cursor)
        let column = preferredColumn ?? (cursor - lineStart)
        preferredColumn = column

        let target: Int
        if up {
            if lineStart == 0 {
                target = 0
            } else {
                let previousEnd = lineStart - 1          // the line break
                let previousStart = startOfLine(endingAt: previousEnd)
                target = previousStart + min(column, previousEnd - previousStart)
            }
        } else {
            let lineEnd = endOfLine(from: cursor)
            if lineEnd == text.count {
                isInStep = false
                return .intoUnseenLine(UnseenLineStep(
                    offset: lineEnd - cursor + 1,
                    column: column,
                    textAtLineEnd: String(text[max(0, lineEnd - 16)..<lineEnd])))
            } else {
                let nextStart = lineEnd + 1
                let nextEnd = endOfLine(from: nextStart)
                target = nextStart + min(column, nextEnd - nextStart)
            }
        }
        let offset = target - cursor
        cursor = target
        return .move(offset)
    }

    /// Index just after the last line break before `index`, or 0.
    private func startOfLine(endingAt index: Int) -> Int {
        var i = index
        while i > 0, !text[i - 1].isNewline { i -= 1 }
        return i
    }

    /// Index of the first line break at or after `index`, or the end.
    private func endOfLine(from index: Int) -> Int {
        var i = index
        while i < text.count, !text[i].isNewline { i += 1 }
        return i
    }
}

/// Moving the cursor down into a line the field hasn't reported.
///
/// The keyboard moves by `offset`, to the end of the line and over the
/// line break, then waits for the field to report the text around the
/// cursor. Once the text before it ends in a line break, the cursor is at
/// the start of the next line and `columnOffset(after:)` finishes the
/// move. If it never does, there was no next line: at the end of the
/// document the move stopped at the line end, and `correction(before:)`
/// undoes a step into text the field hadn't shown.
struct UnseenLineStep: Equatable {
    let offset: Int
    /// The column to land on in the next line.
    let column: Int
    /// The last characters before the line end, as the copy had them.
    let textAtLineEnd: String

    /// Whether the cursor has crossed into the next line.
    func hasCrossed(before: String) -> Bool {
        before.last?.isNewline == true
    }

    /// The move from the start of the next line to the column, clamped
    /// to the line's length.
    func columnOffset(after: String) -> Int {
        let lineLength = after.firstIndex(where: \.isNewline).map { after.distance(from: after.startIndex, to: $0) } ?? after.count
        return min(column, lineLength)
    }

    /// The move that undoes the step when it didn't cross a line break.
    func correction(before: String) -> Int {
        if hasCrossed(before: before) || before.hasSuffix(textAtLineEnd) { return 0 }
        return -1
    }
}
