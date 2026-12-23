// OnboardingStyle.swift
// Colours, keys and the primary button shared by the onboarding pages.

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Onboarding Constants
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

enum OnboardingConstants {
    static let hasCompletedKey = "hasCompletedOnboarding"
    static let keyboardActivatedKey = "keyboardExtensionActivated"

    // Klay brand colours: slate with a bronze accent (see Palette.swift).
    static let stoneBackground  = UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
            : UIColor(red: 0.93, green: 0.94, blue: 0.96, alpha: 1.0)
    }
    /// The accent, the same bronze as the keyboard's. Text on it is
    /// `UIColor.onBronze`: white, or dark in dark mode.
    static let warmAccent       = UIColor.bronze
    static let subtleText       = UIColor.hintText
    /// The accent as text on the slate background (4.8:1 in light mode).
    static let accentText       = UIColor.bronze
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
    config.baseForegroundColor = .onBronze
    config.cornerStyle = .medium

    let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
    config.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font]))

    let button = UIButton(configuration: config)
    button.translatesAutoresizingMaskIntoConstraints = false
    return button
}

/// Makes `button` the page's filled primary action, or a plain text button
/// beside it, so only one action stands out at a time.
func setOnboardingButton(_ button: UIButton, primary: Bool) {
    guard let title = button.configuration?.title else { return }
    var config: UIButton.Configuration = primary ? .filled() : .plain()
    config.title = title
    config.baseBackgroundColor = OnboardingConstants.warmAccent
    config.baseForegroundColor = primary ? .onBronze : OnboardingConstants.accentText
    config.cornerStyle = .medium
    let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
    config.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font]))
    button.configuration = config
}
