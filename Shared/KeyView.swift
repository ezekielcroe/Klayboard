// KeyView.swift
// One key: background, label, swipe hint and VoiceOver name. Used by the
// keyboard and by the preview in the app's Settings.

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - KeyView
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// Spacing between keys, before the user's key height scale.
enum KeyMetrics {
    static let interRowSpacing: CGFloat = 6.0
    static let interKeySpacing: CGFloat = 4.0
    static let edgeInset: CGFloat = 3.0
}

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
    private var isPressed = false
    private let showsHint: Bool

    init(definition: KeyDefinition, shiftState: ShiftState, showsHint: Bool = true) {
        self.definition = definition
        self.showsHint = showsHint
        self.currentShiftState = shiftState
        super.init(frame: .zero)
        setupAppearance()
        observeAppearance()
    }

    required init?(coder: NSCoder) { fatalError() }

    func updateShiftState(_ newState: ShiftState) {
        guard newState != currentShiftState else { return }
        currentShiftState = newState
        applyStyle()
        updateLabelContent()
    }

    private func setupAppearance() {
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous
        // A hairline edge separates the key from the keyboard; the shadow
        // under it stays soft and faint. The tools row has neither.
        if definition.style != .utility {
            layer.borderWidth = 1
            layer.shadowColor = UIColor.black.cgColor
            layer.shadowOffset = CGSize(width: 0, height: 1)
            layer.shadowOpacity = 0.07
            layer.shadowRadius = 1
        }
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

        applyStyle()

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.baselineAdjustment = .alignCenters
        addSubview(label)

        updateLabelContent()

        if showsHint, swipeDownHint(for: definition.altAction) != nil {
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
        guard showsHint else { return }
        altLabel.attributedText = swipeDownHint(for: definition.altAction)
    }

    private func swipeDownHint(for alt: KeyAction?) -> NSAttributedString? {
        let color = definition.style.hint
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: color,
        ]
        switch alt {
        case .character(let c):
            return NSAttributedString(string: c, attributes: attributes)
        case .switchLayout(.numpad):
            let config = UIImage.SymbolConfiguration(pointSize: 9, weight: .medium)
            guard let image = UIImage(systemName: "circle.grid.3x3.fill", withConfiguration: config)?
                .withTintColor(color.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal) else { return nil }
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
            x: bounds.width - 17, y: 2,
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
                attachment.image = img.withTintColor(label.textColor.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal)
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
        isPressed = highlighted
        applyStyle()
    }

    /// Brief tint confirming a swipe or long-press action. An instant
    /// state change, held for 100ms; nothing is animated.
    func flashAlt() {
        isPressed = false
        backgroundColor = .bronzeFlash
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.applyStyle()
        }
    }

    /// Colours come from Palette.swift.
    private func applyStyle() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        layer.borderColor = (isDark ? UIColor(white: 1, alpha: 0.08) : UIColor(white: 0, alpha: 0.08)).cgColor

        let style = definition.style
        if definition.action == .shift, currentShiftState != .off, !isPressed {
            // Shift that is on takes the accent.
            backgroundColor = .keyFill
            label.textColor = .bronzeText
        } else {
            backgroundColor = style.fill(pressed: isPressed)
            label.textColor = style.text
        }
    }

    /// Icons and the edge are drawn in fixed colours, so they are redrawn
    /// when the appearance changes (the system or the keyboard's theme).
    private func observeAppearance() {
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (key: KeyView, _: UITraitCollection) in
            key.applyStyle()
            key.updateLabelContent()
            key.refreshSwipeDownHint()
        }
    }
}
