// OnboardingLayoutTourPage.swift
// Page 3: a tour of the keyboard rows.

import UIKit

// ══════════════════════════════════════════════════════
// MARK: - PAGE 3: Layout Tour
// ══════════════════════════════════════════════════════

final class LayoutTourPage: UIViewController {

    weak var delegate: OnboardingPageDelegate?
    private var rowLabels: [UILabel] = []
    private var rowViews: [UIView] = []
    private var animationTimer: Timer?
    private var currentHighlight = 0

    init(delegate: OnboardingPageDelegate) {
        self.delegate = delegate
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    // Row descriptions for the standard 6-row layout
    private let rowDescriptions = [
        ("Utility Row",  "Cursor jumps, casing, tabs, clipboard history, and layout modes"),
        ("Number Row",   "Dedicated number keys — swipe down for symbols"),
        ("Top Alpha",    "Q–P with symbol alternates on every key"),
        ("Mid Alpha",    "A–L with punctuation alternates"),
        ("Bottom Alpha", "Shift, Z–M, backspace"),
        ("Spacebar Row", "Layout switch, globe, emoji, spacebar, return")
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = OnboardingConstants.stoneBackground

        // ── Title ─────────────────────────────
        let title = UILabel()
        title.text = "Your Keyboard"
        title.font = UIFont.systemFont(ofSize: 28, weight: .semibold)
        title.textColor = .label
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false

        // ── Mini keyboard diagram ─────────────
        let diagramContainer = UIView()
        diagramContainer.translatesAutoresizingMaskIntoConstraints = false

        let rowData: [(String, UIColor)] = [
            ("", UIColor.systemGray5),   // utility row: SF Symbols, see utilityRowText
            ("1   2   3   4   5   6   7   8   9   0", UIColor.systemGray4),
            ("q  w  e  r  t  y  u  i  o  p", UIColor.secondarySystemGroupedBackground),
            ("a  s  d  f  g  h  j  k  l", UIColor.secondarySystemGroupedBackground),
            ("⇧  z  x  c  v  b  n  m  ⌫", UIColor.secondarySystemGroupedBackground),
            ("123   🌐   😊   ⎵ space ⎵   ⏎", UIColor.systemGray4)
        ]

        let rowStack = UIStackView()
        rowStack.axis = .vertical
        rowStack.spacing = 3
        rowStack.translatesAutoresizingMaskIntoConstraints = false

        for (i, (text, bgColor)) in rowData.enumerated() {
            let rowView = UIView()
            rowView.backgroundColor = bgColor
            rowView.layer.cornerRadius = 6
            rowView.translatesAutoresizingMaskIntoConstraints = false

            let label = UILabel()
            label.font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)
            if i == 0 {
                label.attributedText = Self.utilityRowText(font: label.font)
            } else {
                label.text = text
            }
            label.textColor = .label
            label.textAlignment = .center
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 12.0 / 13.0
            label.translatesAutoresizingMaskIntoConstraints = false

            rowView.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: rowView.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
                label.leadingAnchor.constraint(greaterThanOrEqualTo: rowView.leadingAnchor, constant: 4),
                label.trailingAnchor.constraint(lessThanOrEqualTo: rowView.trailingAnchor, constant: -4),
                rowView.heightAnchor.constraint(equalToConstant: i == 0 ? 30 : 34)
            ])

            rowStack.addArrangedSubview(rowView)
            rowViews.append(rowView)
        }

        diagramContainer.addSubview(rowStack)
        NSLayoutConstraint.activate([
            rowStack.topAnchor.constraint(equalTo: diagramContainer.topAnchor),
            rowStack.leadingAnchor.constraint(equalTo: diagramContainer.leadingAnchor),
            rowStack.trailingAnchor.constraint(equalTo: diagramContainer.trailingAnchor),
            rowStack.bottomAnchor.constraint(equalTo: diagramContainer.bottomAnchor)
        ])

        // ── Description label (changes with animation) ──
        let descTitle = UILabel()
        descTitle.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        descTitle.textColor = OnboardingConstants.warmAccent
        descTitle.textAlignment = .center
        descTitle.translatesAutoresizingMaskIntoConstraints = false
        rowLabels.append(descTitle)

        let descBody = UILabel()
        descBody.font = UIFont.systemFont(ofSize: 14, weight: .regular)
        descBody.textColor = OnboardingConstants.subtleText
        descBody.textAlignment = .center
        descBody.numberOfLines = 0
        descBody.translatesAutoresizingMaskIntoConstraints = false
        rowLabels.append(descBody)

        // ── Continue ──────────────────────────
        let nextButton = makePrimaryButton(title: "Next")
        nextButton.addTarget(self, action: #selector(didTapNext), for: .touchUpInside)

        let descStack = UIStackView(arrangedSubviews: [descTitle, descBody])
        descStack.axis = .vertical
        descStack.spacing = 4
        descStack.alignment = .center
        descStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(title)
        view.addSubview(diagramContainer)
        view.addSubview(descStack)
        view.addSubview(nextButton)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 32),
            title.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),

            diagramContainer.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 24),
            diagramContainer.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            diagramContainer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),

            descStack.topAnchor.constraint(equalTo: diagramContainer.bottomAnchor, constant: 24),
            descStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            descStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -32),

            nextButton.widthAnchor.constraint(equalToConstant: 260),
            nextButton.heightAnchor.constraint(equalToConstant: 50),
            nextButton.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            nextButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startHighlightAnimation()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        animationTimer?.invalidate()
        animationTimer = nil
    }

    private func startHighlightAnimation() {
        animationTimer?.invalidate()
        currentHighlight = 0
        highlightRow(0)

        animationTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.currentHighlight = (self.currentHighlight + 1) % self.rowDescriptions.count
            self.highlightRow(self.currentHighlight)
        }
    }

    private func highlightRow(_ index: Int) {
        let (name, desc) = rowDescriptions[index]

        // The border changes instantly; only the scale animates, and not
        // at all under Reduce Motion.
        let scale: CGFloat = UIAccessibility.isReduceMotionEnabled ? 1.0 : 1.03
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseOut) {
            for (i, rv) in self.rowViews.enumerated() {
                if i == index {
                    rv.layer.borderWidth = 2.0
                    rv.layer.borderColor = OnboardingConstants.warmAccent.cgColor
                    rv.transform = CGAffineTransform(scaleX: scale, y: scale)
                } else {
                    rv.layer.borderWidth = 0
                    rv.layer.borderColor = UIColor.clear.cgColor
                    rv.transform = .identity
                }
            }
        }

        UIView.transition(with: rowLabels[0], duration: 0.2, options: .transitionCrossDissolve) {
            self.rowLabels[0].text = name
        }
        UIView.transition(with: rowLabels[1], duration: 0.2, options: .transitionCrossDissolve) {
            self.rowLabels[1].text = desc
        }
    }

    @objc private func didTapNext() { delegate?.onboardingAdvance() }

    /// The utility row as the keyboard draws it: the same SF Symbols, so
    /// copy, paste and delete-word don't depend on font fallback glyphs.
    private static func utilityRowText(font: UIFont) -> NSAttributedString {
        let items: [String] = [
            "sf:chevron.left.2", "sf:chevron.right.2", "Aa", "TAB",
            "sf:doc.on.doc", "sf:doc.on.clipboard", "sf:delete.backward",
            "sf:chevron.left.forwardslash.chevron.right",
        ]
        let config = UIImage.SymbolConfiguration(font: font)
        let out = NSMutableAttributedString()
        for (i, item) in items.enumerated() {
            if i > 0 { out.append(NSAttributedString(string: "   ", attributes: [.font: font])) }
            if item.hasPrefix("sf:"),
               let img = UIImage(systemName: String(item.dropFirst(3)), withConfiguration: config) {
                let attachment = NSTextAttachment(image: img.withTintColor(.label, renderingMode: .alwaysOriginal))
                out.append(NSAttributedString(attachment: attachment))
            } else {
                out.append(NSAttributedString(string: item, attributes: [.font: font]))
            }
        }
        return out
    }
}
