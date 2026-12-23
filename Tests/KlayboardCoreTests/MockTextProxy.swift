import UIKit

/// In-memory stand-in for the host app's text field.
///
/// `cursor` counts Characters, matching how CursorEngine and MacroEngine
/// compute distances. (Real hosts may count UTF-16 units in
/// adjustTextPosition; that difference is not modelled here.)
final class MockTextProxy: NSObject, UITextDocumentProxy {
    var text: String
    var cursor: Int

    init(_ text: String = "", cursor: Int? = nil) {
        self.text = text
        self.cursor = cursor ?? text.count
    }

    // MARK: UITextDocumentProxy

    /// Report only the cursor's own line, and nothing at its edges, as
    /// iOS text views do (measured 23 December 2026).
    var reportsOnlyTheLine = false

    var documentContextBeforeInput: String? {
        let before = text.prefix(cursor)
        guard reportsOnlyTheLine else { return before.isEmpty ? nil : String(before) }
        let line = before.split(separator: "\n", omittingEmptySubsequences: false).last ?? ""
        return line.isEmpty ? nil : String(line)
    }

    var documentContextAfterInput: String? {
        let after = text.dropFirst(cursor)
        guard reportsOnlyTheLine else { return after.isEmpty ? nil : String(after) }
        let line = after.split(separator: "\n", omittingEmptySubsequences: false).first ?? ""
        return line.isEmpty ? nil : String(line)
    }

    /// Text selected at the cursor; not part of `text`.
    var selectedText: String?
    var documentInputMode: UITextInputMode? { nil }
    var documentIdentifier: UUID = UUID()

    func adjustTextPosition(byCharacterOffset offset: Int) {
        selectedText = nil
        cursor = min(max(cursor + offset, 0), text.count)
    }

    func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
    func unmarkText() {}

    // MARK: UIKeyInput

    var hasText: Bool { !text.isEmpty }

    func insertText(_ string: String) {
        selectedText = nil // typing replaces the selection
        let index = text.index(text.startIndex, offsetBy: cursor)
        text.insert(contentsOf: string, at: index)
        cursor += string.count
    }

    func deleteBackward() {
        if selectedText?.isEmpty == false {
            selectedText = nil
            return
        }
        guard cursor > 0 else { return }
        let index = text.index(text.startIndex, offsetBy: cursor - 1)
        text.remove(at: index)
        cursor -= 1
    }
}
