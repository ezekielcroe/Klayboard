// Palette.swift
// Colours shared by the app and the keyboard: slate greys with one bronze
// accent, after the app icon. Text pairs are at least 4.5:1.

import UIKit

extension UIColor {
    /// Red for error messages and destructive text buttons. Plain
    /// `systemRed` is about 3.2:1 on grouped backgrounds, under the 4.5:1
    /// that body-size text needs; this is the same red as iOS shows with
    /// Increase Contrast on (about 5:1 in light mode).
    static let destructiveText = UIColor.systemRed.resolvedColor(
        with: UITraitCollection(accessibilityContrast: .high))
        .withDynamicDark(UIColor.systemRed)

    /// A colour that uses `self` in light mode and `dark` in dark mode.
    private func withDynamicDark(_ dark: UIColor) -> UIColor {
        let light = self
        return UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Slate and Bronze
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

extension UIColor {
    private convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor(hex: light).withDynamicDark(UIColor(hex: dark))
    }

    /// Behind the keys. Matches the backing iOS 27 draws above and below
    /// the keyboard, so no seam shows where the two meet.
    static let keyboardSlate = dynamic(light: 0xE2E3E8, dark: 0x202020)
    /// Letters, digits and the space bar.
    static let keyFill = dynamic(light: 0xFFFFFF, dark: 0x4B515B)
    static let keyText = dynamic(light: 0x16191D, dark: 0xFFFFFF)
    /// Shift, delete, layer keys and the number pad's operators.
    static let modifierFill = dynamic(light: 0xC6CBD3, dark: 0x30353D)
    /// A character key while it is held.
    static let pressedKeyFill = dynamic(light: 0xC6CBD3, dark: 0x6B7380)
    /// Tools row icons, and swipe hints on modifier keys.
    static let slateText = dynamic(light: 0x444C59, dark: 0xBCC3CE)
    /// Swipe hints on character keys: quieter than the key's own label.
    static let hintText = dynamic(light: 0x59616D, dark: 0xD3D8DF)
    /// Panels and popups that float over the keys.
    static let panelFill = dynamic(light: 0xFFFFFF, dark: 0x30353D)

    /// The accent as a fill, with `onBronze` for text on it.
    static let bronze = dynamic(light: 0x8F5E36, dark: 0xD9A370)
    static let bronzePressed = dynamic(light: 0x744A29, dark: 0xE9BE93)
    static let onBronze = dynamic(light: 0xFFFFFF, dark: 0x1C1F24)
    /// The accent as text or an icon on a key or panel.
    static let bronzeText = dynamic(light: 0x8F5E36, dark: 0xE9BE93)
    /// Flashed behind a key when a swipe or hold did something.
    static let bronzeFlash = dynamic(light: 0xE3CDB8, dark: 0x7A5F47)
}

extension KeyStyle {
    func fill(pressed: Bool) -> UIColor {
        switch self {
        case .standard, .spacebar: return pressed ? .pressedKeyFill : .keyFill
        // Pressed, these take the character keys' colour, as on iOS.
        case .modifier, .operation: return pressed ? .keyFill : .modifierFill
        // The tools row has no key shapes until one is touched.
        case .utility:             return pressed ? .modifierFill : .clear
        case .action:              return pressed ? .bronzePressed : .bronze
        }
    }

    var text: UIColor {
        switch self {
        case .standard, .spacebar, .modifier, .operation: return .keyText
        case .utility: return .slateText
        case .action:  return .onBronze
        }
    }

    var hint: UIColor {
        switch self {
        case .standard, .spacebar: return .hintText
        case .action:              return .onBronze
        case .modifier, .operation, .utility: return .slateText
        }
    }
}
