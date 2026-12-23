// KeyPopupView.swift
// The magnified preview shown above a pressed key. On a swipe, its
// character slides out and the one the swipe typed slides in.

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Key Popup View (magnified preview)
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

final class KeyPopupView: UIView {

    private static let slideDuration: TimeInterval = 0.2
    /// How long the new character stays before the popup goes.
    private static let holdDuration: TimeInterval = 0.15

    /// Clips the sliding characters. The popup itself can't clip, because
    /// that would cut off its shadow.
    private let clip = UIView()
    private let label: UILabel

    init(keyView: KeyView, shiftState: ShiftState) {
        label = Self.makeLabel()
        super.init(frame: .zero)

        let popW: CGFloat = max(keyView.frame.width + 12, 44)
        let popH: CGFloat = 56
        let originX = keyView.frame.midX - popW / 2
        let originY = keyView.frame.minY - popH - 4

        frame = CGRect(x: originX, y: max(originY, 0), width: popW, height: popH)
        // Must not receive touches. The popup covers the row above the
        // pressed key; during two-thumb typing the other thumb lands on it,
        // and when the popup is removed that touch's touchesEnded never
        // reaches KeyboardRenderView — the keystroke is dropped, the key
        // stays highlighted, and per-touch state (timers, pickers) leaks.
        isUserInteractionEnabled = false
        backgroundColor = .keyFill
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = UIColor.separator.cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.07
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 2)

        clip.frame = bounds
        clip.clipsToBounds = true
        clip.layer.cornerRadius = layer.cornerRadius
        addSubview(clip)

        label.frame = clip.bounds
        clip.addSubview(label)

        let text = keyView.definition.label
        if !text.hasPrefix("sf:") {
            switch shiftState {
            case .off: label.text = text
            case .shifted, .capsLock: label.text = text.uppercased()
            }
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Slides to the character a swipe typed, in the swipe's direction,
    /// then removes the popup. With Reduce Motion on, the character
    /// changes in place.
    func slideAndRemove(to text: String, up: Bool) {
        let incoming = Self.makeLabel()
        incoming.text = text
        incoming.frame = clip.bounds
        clip.addSubview(incoming)

        guard !UIAccessibility.isReduceMotionEnabled else {
            label.isHidden = true
            remove(after: Self.slideDuration + Self.holdDuration)
            return
        }

        let travel = up ? -clip.bounds.height : clip.bounds.height
        incoming.transform = CGAffineTransform(translationX: 0, y: -travel)
        UIView.animate(withDuration: Self.slideDuration, delay: 0, options: .curveEaseOut) {
            self.label.transform = CGAffineTransform(translationX: 0, y: travel)
            incoming.transform = .identity
        }
        remove(after: Self.slideDuration + Self.holdDuration)
    }

    private func remove(after delay: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.removeFromSuperview()
        }
    }

    private static func makeLabel() -> UILabel {
        let label = UILabel()
        label.textAlignment = .center
        label.textColor = .keyText
        label.font = UIFont.systemFont(ofSize: 28, weight: .regular)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        return label
    }
}
