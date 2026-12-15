// OnboardingHiddenPowersPage.swift
// Page 4: gestures and shortcuts.

import UIKit

// ══════════════════════════════════════════════════════
// MARK: - PAGE 4: Hidden Powers
// ══════════════════════════════════════════════════════

final class HiddenPowersPage: UIViewController {

    weak var delegate: OnboardingPageDelegate?

    init(delegate: OnboardingPageDelegate) {
        self.delegate = delegate
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = OnboardingConstants.stoneBackground

        // ── Title ─────────────────────────────
        let title = UILabel()
        title.text = "Hidden Superpowers"
        title.font = UIFont.systemFont(ofSize: 28, weight: .semibold)
        title.textColor = .label
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false

        // ── Feature cards ─────────────────────
        let cards = [
            makeFeatureCard(
                icon: "hand.draw",
                title: "Swipe for Symbols and Capitals",
                body: "Every letter and number key has a secondary character. Swipe down to type it instantly. Swipe up on a letter to type its capital.\n\nq → {    w → }    1 → !    2 → @"
            ),
            makeFeatureCard(
                icon: "character.magnify",
                title: "Hold for Accents & More",
                body: "Hold any letter to open a picker with accents and special characters — slide to choose, release to type.\n\ne → é è ê    p → π    v → √    g → ©"
            ),
            makeFeatureCard(
                icon: "cursorarrow.motionlines",
                title: "Spacebar Trackpad",
                body: "Hold the spacebar, then slide — the cursor follows your finger. Release to drop it exactly where you need it."
            ),
            makeFeatureCard(
                icon: "face.smiling",
                title: "Emoji, One Tap Away",
                body: "Tap the emoji key next to the spacebar for a full picker with categories and your recents. No keyboard switching."
            ),
            makeFeatureCard(
                icon: "space",
                title: "Double-Space → Period",
                body: "Tap space twice quickly after a word and Klayboard inserts a period + space, then auto-shifts for the next sentence."
            ),
            makeFeatureCard(
                icon: "text.alignleft",
                title: "Shift-Tab & Case Cycling",
                body: "Swipe down on TAB to instantly un-indent. Tap Aa to cycle the previous word's casing: lower → Title → UPPER."
            ),
            makeFeatureCard(
                icon: "doc.on.clipboard",
                title: "Local Clipboard History",
                body: "Swipe down on the Paste icon to reveal a scrollable history of your recent copies right inside the keyboard.\n\niOS may show a paste notice the first time — that's the system confirming Klayboard only reads your clipboard when you open this panel."
            )
        ]

        let cardStack = UIStackView(arrangedSubviews: cards)
        cardStack.axis = .vertical
        cardStack.spacing = 12
        cardStack.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = UIScrollView()
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        // ── Continue ──────────────────────────
        let nextButton = makePrimaryButton(title: "Next")
        nextButton.addTarget(self, action: #selector(didTapNext), for: .touchUpInside)

        scrollView.addSubview(cardStack)
        view.addSubview(title)
        view.addSubview(scrollView)
        view.addSubview(nextButton)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 32),
            title.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),

            scrollView.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 20),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: nextButton.topAnchor, constant: -16),

            cardStack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            cardStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            cardStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            cardStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -8),

            nextButton.widthAnchor.constraint(equalToConstant: 260),
            nextButton.heightAnchor.constraint(equalToConstant: 50),
            nextButton.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            nextButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60)
        ])
    }

    private func makeFeatureCard(icon: String, title: String, body: String) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor.secondarySystemGroupedBackground
        card.layer.cornerRadius = 12
        card.translatesAutoresizingMaskIntoConstraints = false

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
        let iconView = UIImageView(image: UIImage(systemName: icon, withConfiguration: iconConfig))
        iconView.tintColor = OnboardingConstants.warmAccent
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textColor = .label

        let bodyLabel = UILabel()
        bodyLabel.text = body
        bodyLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        bodyLabel.textColor = OnboardingConstants.subtleText
        bodyLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [titleLabel, bodyLabel])
        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(iconView)
        card.addSubview(textStack)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            iconView.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            iconView.widthAnchor.constraint(equalToConstant: 28),

            textStack.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            textStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            textStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
        ])

        return card
    }

    @objc private func didTapNext() { delegate?.onboardingAdvance() }
}
