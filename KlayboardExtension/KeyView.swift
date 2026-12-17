// KeyView.swift
// One key: background, label, swipe hint and VoiceOver name.

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - KeyView
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// Lightweight view for a single key. Uses CALayer for rendering.
final class KeyView: UIView {

    let definition: KeyDefinition
    /// Runs a key's swipe-down action for VoiceOver, which can't swipe on
    /// a key. Set by the render view.
    var onAccessibilitySwipeDown: ((KeyAction) -> Void)?
    /// Gap-filled touch target, in the keyboard's coordinate space.
    /// Set by KeyboardRenderView.layoutKeys().
    var hitRect: CGRect = .zero
    private let label = UILabel()
    private let altLabel = UILabel()
    private var currentShiftState: ShiftState

    init(definition: KeyDefinition, shiftState: ShiftState) {
        self.definition = definition
        self.currentShiftState = shiftState
        super.init(frame: .zero)
        setupAppearance()
        observeAppearance()
    }

    required init?(coder: NSCoder) { fatalError() }

    func updateShiftState(_ newState: ShiftState) {
        guard newState != currentShiftState else { return }
        currentShiftState = newState
        updateLabelContent()
    }

    private func setupAppearance() {
        layer.cornerRadius = 5
        // A hairline edge separates the key from the keyboard; the shadow
        // under it stays soft and faint.
        layer.borderWidth = 1
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowOpacity = 0.07
        layer.shadowRadius = 1
        layer.masksToBounds = false

        // VoiceOver: each key is a keyboard key. The render view's touch
        // handling receives VoiceOver's activation like any other touch.
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        // Layer switches on swipe down (123 → Symbols, ABC → number pad)
        // are offered in the VoiceOver actions rotor.
        if let alt = definition.altAction, case .switchLayout(let id) = alt {
            let name = id == .numpad ? "Number pad" : "Symbols"
            accessibilityCustomActions = [UIAccessibilityCustomAction(name: name) { [weak self] _ in
                guard let self, let run = self.onAccessibilitySwipeDown else { return false }
                run(alt)
                return true
            }]
        }

        applyStyle(definition.style, highlighted: false)

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.baselineAdjustment = .alignCenters
        addSubview(label)

        updateLabelContent()

        if Self.swipeDownHint(for: definition.altAction, traits: traitCollection) != nil {
            altLabel.textAlignment = .right
            addSubview(altLabel)
            refreshSwipeDownHint()
        }
    }

    /// The small corner label for a key's swipe-down action: the
    /// character it types, or a sign for the layer it opens.
    /// Rebuilt when the appearance changes: an image hint is drawn in a
    /// fixed colour, unlike text.
    private func refreshSwipeDownHint() {
        altLabel.attributedText = Self.swipeDownHint(for: definition.altAction, traits: traitCollection)
    }

    private static func swipeDownHint(for alt: KeyAction?, traits: UITraitCollection) -> NSAttributedString? {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]
        switch alt {
        case .character(let c):
            return NSAttributedString(string: c, attributes: attributes)
        case .switchLayout(.numpad):
            let config = UIImage.SymbolConfiguration(pointSize: 9, weight: .medium)
            guard let image = UIImage(systemName: "circle.grid.3x3.fill", withConfiguration: config)?
                .withTintColor(UIColor.secondaryLabel.resolvedColor(with: traits), renderingMode: .alwaysOriginal) else { return nil }
            let attachment = NSTextAttachment()
            attachment.image = image
            return NSAttributedString(attachment: attachment)
        case .switchLayout(.symbols):
            return NSAttributedString(string: "#", attributes: attributes)
        default:
            return nil
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 2, dy: 2)
        altLabel.frame = CGRect(
            x: bounds.width - 16, y: 1,
            width: 14, height: 15
        )
    }

    private func updateLabelContent() {
        let text = definition.label
        updateAccessibility()

        if text.hasPrefix("sf:") {
            let symbolName = resolveSymbolName(String(text.dropFirst(3)))
            let pointSize: CGFloat = definition.style == .utility ? 14 : 18
            let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
            if let img = UIImage(systemName: symbolName, withConfiguration: config) {
                let attachment = NSTextAttachment()
                attachment.image = img.withTintColor(label.textColor ?? .label, renderingMode: .alwaysOriginal)
                label.attributedText = NSAttributedString(attachment: attachment)
            } else {
                label.font = UIFont.systemFont(ofSize: pointSize)
                label.text = symbolName
            }
            return
        }

        let displayText: String
        switch currentShiftState {
        case .off:
            displayText = text
        case .shifted, .capsLock:
            if case .character = definition.action {
                displayText = text.uppercased()
            } else {
                displayText = text
            }
        }
        let fontSize: CGFloat = definition.style == .utility ? 13 : 20
        label.font = UIFont.systemFont(ofSize: fontSize, weight: .regular)
        label.text = displayText
    }

    private func updateAccessibility() {
        let name = definition.accessibilityName
        if case .character = definition.action, currentShiftState != .off {
            accessibilityLabel = name.uppercased()
        } else {
            accessibilityLabel = name
        }
        if definition.action == .shift {
            switch currentShiftState {
            case .off:      accessibilityValue = nil
            case .shifted:  accessibilityValue = "on"
            case .capsLock: accessibilityValue = "caps lock"
            }
        }
    }

    private func resolveSymbolName(_ baseName: String) -> String {
        guard definition.action == .shift else { return baseName }
        switch currentShiftState {
        case .off:      return "shift"
        case .shifted:  return "shift.fill"
        case .capsLock: return "capslock.fill"
        }
    }

    func setHighlighted(_ highlighted: Bool) {
        applyStyle(definition.style, highlighted: highlighted)
    }

    /// Brief tint confirming a swipe or long-press action. An instant
    /// state change, held for 100ms; nothing is animated.
    func flashAlt() {
        backgroundColor = UIColor.systemBlue.withAlphaComponent(0.3)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self else { return }
            self.applyStyle(self.definition.style, highlighted: false)
        }
    }

    private func applyStyle(_ style: KeyStyle, highlighted: Bool) {
        let isDark = traitCollection.userInterfaceStyle == .dark
        layer.borderColor = (isDark ? UIColor(white: 1, alpha: 0.08) : UIColor(white: 0, alpha: 0.08)).cgColor

        if highlighted {
            backgroundColor = UIColor.systemBlue.withAlphaComponent(0.4)
            label.textColor = .white
            return
        }

        switch style {
        case .standard:
            backgroundColor = isDark ? UIColor(white: 0.35, alpha: 1) : .white
            label.textColor = isDark ? .white : .black
        case .modifier:
            backgroundColor = isDark ? UIColor(white: 0.22, alpha: 1) : UIColor(white: 0.72, alpha: 1)
            label.textColor = isDark ? .white : .black
        case .utility:
            backgroundColor = isDark ? UIColor(white: 0.18, alpha: 1) : UIColor(white: 0.82, alpha: 1)
            label.textColor = UIColor.systemBlue
        case .spacebar:
            backgroundColor = isDark ? UIColor(white: 0.35, alpha: 1) : .white
            label.textColor = isDark ? .white : .black
        }
    }

    /// Light and dark colours are set by hand, so they are redrawn when
    /// the appearance changes (the system or the keyboard's own theme).
    private func observeAppearance() {
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (key: KeyView, _: UITraitCollection) in
            key.applyStyle(key.definition.style, highlighted: false)
            key.updateLabelContent()
            key.refreshSwipeDownHint()
        }
    }
}
