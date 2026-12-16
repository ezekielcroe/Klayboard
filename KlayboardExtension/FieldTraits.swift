// FieldTraits.swift
// What the focused text field asks of the keyboard: a number pad, a return
// key label, a dark appearance. Read from the document proxy whenever the
// text or the field changes; the keyboard only rebuilds when it differs.

import UIKit

struct FieldTraits: Equatable {
    /// Number, decimal, phone and one-time-code fields.
    var wantsNumberPad: Bool
    /// The label the return key should show, or nil for "return".
    var returnLabel: String?
    /// The field asked for a dark keyboard.
    var prefersDark: Bool

    static let plain = FieldTraits(wantsNumberPad: false, returnLabel: nil, prefersDark: false)

    init(wantsNumberPad: Bool, returnLabel: String?, prefersDark: Bool) {
        self.wantsNumberPad = wantsNumberPad
        self.returnLabel = returnLabel
        self.prefersDark = prefersDark
    }

    init(keyboardType: UIKeyboardType?,
         returnKeyType: UIReturnKeyType?,
         textContentType: UITextContentType?,
         keyboardAppearance: UIKeyboardAppearance?) {
        self.wantsNumberPad = Self.isNumeric(keyboardType ?? .default)
            || textContentType == .oneTimeCode
        self.returnLabel = Self.label(for: returnKeyType ?? .default)
        self.prefersDark = keyboardAppearance == .dark
    }

    init(proxy: UITextDocumentProxy) {
        self.init(keyboardType: proxy.keyboardType,
                  returnKeyType: proxy.returnKeyType,
                  textContentType: proxy.textContentType,
                  keyboardAppearance: proxy.keyboardAppearance)
    }

    /// Fields whose system keyboard is a keypad. iOS never shows a custom
    /// keyboard in `.phonePad` fields; it is listed for completeness.
    /// `.numbersAndPunctuation`
    /// is left out: iOS shows its full symbols page there, and the
    /// standard layout already has a number row.
    static func isNumeric(_ type: UIKeyboardType) -> Bool {
        switch type {
        case .numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad:
            return true
        default:
            return false
        }
    }

    /// The return key's label for a field, in the words the iOS keyboard
    /// uses. nil keeps the layout's own label.
    static func label(for type: UIReturnKeyType) -> String? {
        switch type {
        case .go:                      return "Go"
        case .google, .yahoo, .search: return "Search"
        case .join:                    return "Join"
        case .next:                    return "Next"
        case .route:                   return "Route"
        case .send:                    return "Send"
        case .done:                    return "Done"
        case .emergencyCall:           return "Emergency"
        case .continue:                return "Continue"
        case .default:                 return nil
        @unknown default:              return nil
        }
    }
}

extension KeyboardTheme {
    /// The interface style to force on the keyboard. Automatic follows the
    /// system unless the field asks for a dark keyboard.
    func interfaceStyle(fieldPrefersDark: Bool) -> UIUserInterfaceStyle {
        switch self {
        case .automatic: return fieldPrefersDark ? .dark : .unspecified
        case .light:     return .light
        case .dark:      return .dark
        }
    }
}
