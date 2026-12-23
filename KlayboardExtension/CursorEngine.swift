// CursorEngine.swift
// Word-level cursor movement, word deletion, line deletion, and case toggling.
// All operations go through UITextDocumentProxy — the only text access iOS allows.

import UIKit

extension UITextDocumentProxy {
    /// The selected text, or nil when nothing is selected.
    var selection: String? {
        guard let text = selectedText, !text.isEmpty else { return nil }
        return text
    }
}

extension String {
    /// Hosts may shorten a long selection when they report it, so text
    /// this long may not be all of it. Never replace a selection with it.
    var mayBeCutOffSelection: Bool { count >= 80 }
}

/// Fields report only the text near the cursor, often just its own line,
/// and nothing at all at the edge of a line. "Nothing reported" therefore
/// doesn't mean the field ends there: the keys then move or delete by one
/// character, which crosses the line break, and does nothing if this is
/// the end of the text.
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
    /// 1 when the field reports nothing (see above).
    private func distanceToPreviousWordBoundary(proxy: UITextDocumentProxy) -> Int {
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else { return 1 }

        let chars = Array(before)
        var i = chars.count - 1

        // Skip trailing whitespace/punctuation
        while i >= 0, isWordBreak(chars[i]) { i -= 1 }
        // Skip the word body
        while i >= 0, !isWordBreak(chars[i]) { i -= 1 }

        return chars.count - (i + 1)
    }

    /// Returns the number of characters from the cursor to the next word end.
    /// 1 when the field reports nothing (see above).
    private func distanceToNextWordBoundary(proxy: UITextDocumentProxy) -> Int {
        guard let after = proxy.documentContextAfterInput, !after.isEmpty else { return 1 }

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
        proxy.adjustTextPosition(byCharacterOffset: -distanceToPreviousWordBoundary(proxy: proxy))
    }

    func moveForwardByWord(proxy: UITextDocumentProxy) {
        proxy.adjustTextPosition(byCharacterOffset: distanceToNextWordBoundary(proxy: proxy))
    }
    
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Indentation
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Reads backwards from the cursor. Removes 1 tab character, or up to 4 spaces.
    /// Does nothing with text selected, which deleting would remove.
    func shiftTab(proxy: UITextDocumentProxy) {
        guard proxy.selection == nil else { return }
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

    /// Deletes the selection, or else the previous word (equivalent to
    /// Opt+Backspace on macOS).
    func deleteBackwardWord(proxy: UITextDocumentProxy) {
        let deletions = proxy.selection == nil ? distanceToPreviousWordBoundary(proxy: proxy) : 1
        for _ in 0..<deletions {
            proxy.deleteBackward()
        }
    }

    /// Deletes the selection, or else the character after the cursor. The
    /// keyboard API can only delete backwards, so the cursor steps over the
    /// character first. Offsets count Characters, as the word moves do.
    /// When nothing is reported after the cursor it does nothing: at the
    /// end of the text the step wouldn't move, and the delete would take
    /// the character before the cursor.
    func deleteForward(proxy: UITextDocumentProxy) {
        guard proxy.selection == nil else {
            proxy.deleteBackward()
            return
        }
        guard let after = proxy.documentContextAfterInput, !after.isEmpty else { return }
        proxy.adjustTextPosition(byCharacterOffset: 1)
        proxy.deleteBackward()
    }

    /// Deletes everything from the cursor back to the start of the line,
    /// plus any selected text, and returns what it removed. On a long line
    /// the host may report only the nearest part; only that part is
    /// deleted, so the returned text always matches it. With nothing before
    /// the cursor on its line, it joins the line above and returns "".
    @discardableResult
    func deleteToLineStart(proxy: UITextDocumentProxy) -> String {
        let before = proxy.documentContextBeforeInput ?? ""
        let line = before.split(separator: "\n", omittingEmptySubsequences: false).last ?? ""
        let selected = proxy.selection ?? ""

        // The first delete removes a whole selection.
        for _ in 0..<max(line.count + (selected.isEmpty ? 0 : 1), 1) {
            proxy.deleteBackward()
        }
        return String(line) + selected
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Case Toggle
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Cycles the case (lower → Title → UPPER → lower) of the selection, or
    /// else of the previous word, and replaces it in place. Returns false
    /// when the selection is too long to replace safely.
    @discardableResult
    func toggleCase(proxy: UITextDocumentProxy) -> Bool {
        if let selection = proxy.selection {
            guard !selection.mayBeCutOffSelection else { return false }
            proxy.insertText(Self.nextCase(of: selection))
            return true
        }
        guard let before = proxy.documentContextBeforeInput, !before.isEmpty else { return true }

        // Extract the last word
        let chars = Array(before)
        var end = chars.count - 1

        // Skip trailing whitespace
        while end >= 0, isWordBreak(chars[end]) { end -= 1 }
        guard end >= 0 else { return true }

        var start = end
        while start > 0, !isWordBreak(chars[start - 1]) { start -= 1 }

        // Delete from word start to cursor, then put back the word and any
        // punctuation or spaces after it.
        for _ in start..<chars.count {
            proxy.deleteBackward()
        }
        proxy.insertText(Self.nextCase(of: String(chars[start...end])) + String(chars[(end + 1)...]))
        return true
    }

    private static func nextCase(of text: String) -> String {
        let title = text.prefix(1).uppercased() + text.dropFirst().lowercased()
        if text == text.lowercased() { return title }
        // A one-letter word ("A") is both Title and UPPER, so it skips
        // UPPER and goes straight back to lower.
        if text == title && text != text.uppercased() { return text.uppercased() }
        // UPPER or mixed
        return text.lowercased()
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
