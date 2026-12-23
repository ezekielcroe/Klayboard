// KeyboardPreviewView.swift
// A small picture of the keyboard as it is set up now, shown above the
// settings. It draws the keyboard's own key views, scaled to fit.

import UIKit

final class KeyboardPreviewView: UIView {

    /// The width the keys are laid out at before scaling: a typical
    /// iPhone, or a wide screen for the split keyboard.
    private static let phoneWidth: CGFloat = 402
    private static let wideWidth: CGFloat = 760
    private static let boardPadding: CGFloat = 6

    /// The keyboard, at full size and scaled down by its transform.
    private let board = UIView()
    private let caption = UILabel()

    private var config: UserConfiguration?
    /// The split only appears on wide screens, so on a phone the preview
    /// shows a wide keyboard while the split settings are being changed.
    private var showsWideKeyboard = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        board.backgroundColor = .keyboardSlate
        board.layer.cornerRadius = 16
        board.layer.cornerCurve = .continuous
        addSubview(board)

        caption.text = "Split on wide screens"
        caption.font = .systemFont(ofSize: 13)
        caption.textColor = .secondaryLabel
        caption.textAlignment = .center
        caption.isHidden = true
        addSubview(caption)

        isAccessibilityElement = true
        accessibilityTraits = .image
        accessibilityLabel = "Keyboard preview"
    }

    required init?(coder: NSCoder) { fatalError() }

    func show(_ new: UserConfiguration) {
        if let old = config {
            if old.splitsOnWideScreens != new.splitsOnWideScreens || old.splitGap != new.splitGap {
                showsWideKeyboard = new.splitsOnWideScreens
            } else if old.activeLayoutID != new.activeLayoutID || old.altScheme != new.altScheme
                        || old.rowMode != new.rowMode || old.height != new.height {
                // Stays wide through anything else: a slider reports its
                // last value twice.
                showsWideKeyboard = false
            }
        }
        config = new
        switch new.theme {
        case .automatic: board.overrideUserInterfaceStyle = .unspecified
        case .light:     board.overrideUserInterfaceStyle = .light
        case .dark:      board.overrideUserInterfaceStyle = .dark
        }
        rebuild()
    }

    private var isSplit: Bool {
        guard let config, config.splitsOnWideScreens else { return false }
        return showsWideKeyboard || bounds.width >= SplitLayout.minimumWidth
    }

    private func rebuild() {
        board.subviews.forEach { $0.removeFromSuperview() }
        guard let config else { return }

        let split = isSplit
        let width = split ? Self.wideWidth : Self.phoneWidth
        let scale = config.height.clamped
        let rows = BaseLayouts
            .layout(for: config.activeLayoutID, rowMode: config.rowMode, altScheme: config.altScheme)
            .removingKey(withID: "globe")
            .applying(overrides: config.overrides)
            .visibleRows(mode: config.rowMode, utilityExpanded: false)

        let keysWidth = split ? SplitLayout.keyAreaWidth(usableWidth: width, gap: CGFloat(config.splitGap)) : width
        var y = Self.boardPadding
        for row in rows {
            let (keys, rightStart) = split ? SplitLayout.split(row) : (row.keys, row.keys.count)
            let units = keys.reduce(CGFloat(0)) { $0 + $1.widthMultiplier }
            let spacing = KeyMetrics.interKeySpacing * CGFloat(max(keys.count - 1, 0)) + KeyMetrics.edgeInset * 2
            let unitWidth = (keysWidth - spacing) / units
            let height = row.baseHeight * scale
            var x = Self.boardPadding + KeyMetrics.edgeInset
            for (i, key) in keys.enumerated() {
                if i == rightStart, i > 0 { x += width - keysWidth }
                let keyView = KeyView(definition: key, shiftState: .off, showsHint: config.showsSwipeHints)
                keyView.frame = CGRect(x: x, y: y, width: unitWidth * key.widthMultiplier, height: height)
                board.addSubview(keyView)
                x += keyView.frame.width + KeyMetrics.interKeySpacing
            }
            y += height + KeyMetrics.interRowSpacing
        }
        board.bounds = CGRect(x: 0, y: 0, width: width + Self.boardPadding * 2,
                              height: y - KeyMetrics.interRowSpacing + Self.boardPadding)
        caption.isHidden = !(split && bounds.width < SplitLayout.minimumWidth)
        accessibilityValue = split ? "Split" : nil
        setNeedsLayout()
    }

    private var laidOutWidth: CGFloat = 0

    override func layoutSubviews() {
        super.layoutSubviews()
        // Crossing the split width (unfolding, rotating) changes the keys.
        if (laidOutWidth >= SplitLayout.minimumWidth) != (bounds.width >= SplitLayout.minimumWidth) {
            laidOutWidth = bounds.width
            rebuild()
        }
        laidOutWidth = bounds.width

        guard board.bounds.width > 0, bounds.height > 0 else { return }
        // Taller keys grow the board until it fills the height; past that
        // the whole board shrinks a little.
        let fit = min(bounds.width / board.bounds.width,
                      bounds.height / board.bounds.height, 0.72)
        board.transform = CGAffineTransform(scaleX: fit, y: fit)
        board.center = CGPoint(x: bounds.midX, y: bounds.midY)
        let captionHeight = caption.intrinsicContentSize.height
        caption.frame = CGRect(x: 0, y: min(board.frame.maxY + 6, bounds.height - captionHeight),
                               width: bounds.width, height: captionHeight)
    }
}
