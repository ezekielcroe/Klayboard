// Palette.swift
// Colours shared by the app and the keyboard.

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
