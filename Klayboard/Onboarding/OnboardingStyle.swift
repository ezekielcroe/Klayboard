// OnboardingStyle.swift
// Colours, keys and the primary button shared by the onboarding pages.

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Onboarding Constants
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

enum OnboardingConstants {
    static let hasCompletedKey = "hasCompletedOnboarding"
    static let keyboardActivatedKey = "keyboardExtensionActivated"

    // Klay brand colors — warm, grounded stone palette
    static let stoneBackground  = UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1.0)
            : UIColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1.0)
    }
    /// The app's accent (Assets: AccentColor), terracotta. Dark enough for
    /// white button text at 4.5:1; lighter in dark mode.
    static let warmAccent       = UIColor(named: "AccentColor") ?? UIColor(red: 0.62, green: 0.42, blue: 0.24, alpha: 1.0)
    static let subtleText       = UIColor.secondaryLabel
}

// ══════════════════════════════════════════════════════
// MARK: - Shared UI Helpers
// ══════════════════════════════════════════════════════

/// Creates a styled primary action button used across all onboarding pages.
/// Uses UIButton.Configuration for modern, built-in tap animations and alignment.
func makePrimaryButton(title: String) -> UIButton {
    var config = UIButton.Configuration.filled()
    config.title = title
    config.baseBackgroundColor = OnboardingConstants.warmAccent
    config.baseForegroundColor = .white
    config.cornerStyle = .medium

    let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
    config.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font]))

    let button = UIButton(configuration: config)
    button.translatesAutoresizingMaskIntoConstraints = false
    return button
}
