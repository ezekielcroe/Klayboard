// VariantPickerView.swift
// The accent picker shown above a key on long-press.

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - VariantPickerView
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// Horizontal slide-to-select accent picker shown above a key on long-press.
/// Selection is driven purely by the touch's x-coordinate in the keyboard's
/// coordinate space, so the finger can stay down on the key row (system
/// keyboard behavior) rather than having to travel up into the popup.
final class VariantPickerView: UIView {

    private let variants: [String]
    private var cells: [UILabel] = []
    private var selectedIndex: Int = 0

    private let cellWidth: CGFloat
    private let cellHeight: CGFloat = 42
    private let inset: CGFloat = 4

    var selectedVariant: String { variants[selectedIndex] }

    init(keyView: KeyView, variants: [String], containerBounds: CGRect) {
        self.variants = variants

        // Preferred cell width is 34pt; shrink uniformly if the full set
        // would overflow the keyboard width (floor 24pt keeps cells tappable).
        let preferred: CGFloat = 34
        let available = containerBounds.width - 8 - 8 // side margins + insets
        let fitted = available / CGFloat(max(variants.count, 1))
        self.cellWidth = max(24, min(preferred, fitted))

        let width = cellWidth * CGFloat(variants.count) + inset * 2
        let height = cellHeight + inset * 2

        var originX = keyView.frame.midX - width / 2
        originX = max(4, min(originX, containerBounds.width - width - 4))
        let originY = max(keyView.frame.minY - height - 6, 0)

        super.init(frame: CGRect(x: originX, y: originY, width: width, height: height))

        // Must not receive touches: if another finger lands on the picker,
        // its touch would be owned by this view and lost when it is removed.
        isUserInteractionEnabled = false
        backgroundColor = UIColor.systemBackground
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = UIColor.separator.cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.07
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 2)

        for (i, v) in variants.enumerated() {
            let lbl = UILabel(frame: CGRect(
                x: inset + CGFloat(i) * cellWidth,
                y: inset,
                width: cellWidth,
                height: cellHeight
            ))
            lbl.text = v
            lbl.textAlignment = .center
            lbl.font = UIFont.systemFont(ofSize: 22, weight: .regular)
            lbl.layer.cornerRadius = 6
            lbl.layer.masksToBounds = true
            addSubview(lbl)
            cells.append(lbl)
        }

        select(0)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// `pt` is in the SUPERVIEW's (keyboard's) coordinate space.
    /// Only the x-coordinate matters; the finger may remain on the key row.
    func updateSelection(forTouchAt pt: CGPoint) {
        let localX = pt.x - frame.minX - inset
        let idx = Int(floor(localX / cellWidth))
        select(max(0, min(variants.count - 1, idx)))
    }

    private func select(_ index: Int) {
        selectedIndex = index
        styleCells()
    }

    private func styleCells() {
        for (i, cell) in cells.enumerated() {
            if i == selectedIndex {
                cell.backgroundColor = UIColor.systemBlue
                cell.textColor = .white
            } else {
                cell.backgroundColor = .clear
                cell.textColor = .label
            }
        }
    }
}
