// OnboardingTryItPage.swift
// Page 5: a practice field that stays above the keyboard.

import UIKit

// ══════════════════════════════════════════════════════
// MARK: - PAGE 5: Try It (Dynamic Keyboard Avoidance)
// ══════════════════════════════════════════════════════

final class TryItPage: UIViewController {

    weak var delegate: OnboardingPageDelegate?

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let textView = UITextView()
    private var challengeLabels: [UILabel] = []
    private let doneButton = makePrimaryButton(title: "Finish Setup")

    // Challenges for the user to try
    private let challenges = [
        ("Type anything", "Start typing a sentence"),
        ("Swipe down on \"1\"", "You should get \"!\""),
        ("Hold \"e\", then slide", "Pick é from the popup"),
        ("Tap the 😊 key", "Browse and insert an emoji"),
        ("Hold the spacebar, then slide", "The cursor follows your finger"),
        ("Swipe up from spacebar", "Dismisses the keyboard — tap to return")
    ]

    private var keyboardDismissed = false

    // Cursor-challenge detection: adjustTextPosition changes the selection
    // without changing the text, so several consecutive selection changes
    // with identical text indicate a trackpad drag rather than a tap.
    private var lastTextSnapshot = ""
    private var selectionMovesWithoutTextChange = 0
    private var cursorChallengeDone = false

    init(delegate: OnboardingPageDelegate) {
        self.delegate = delegate
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = OnboardingConstants.stoneBackground

        setupKeyboardObservers()

        // Tap anywhere to re-focus text view
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(didTapBackground))
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)

        // ── Floating Action Button ────────────
        doneButton.addTarget(self, action: #selector(didTapDone), for: .touchUpInside)
        view.addSubview(doneButton)

        // Sits 60pt above the safe area, or 16pt above the keyboard when the
        // keyboard is taller than that. keyboardLayoutGuide tracks the
        // keyboard through resizes (fold/unfold) with no frame math.
        let restingBottom = doneButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60)
        restingBottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            doneButton.widthAnchor.constraint(equalToConstant: 260),
            doneButton.heightAnchor.constraint(equalToConstant: 50),
            doneButton.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            doneButton.bottomAnchor.constraint(lessThanOrEqualTo: view.keyboardLayoutGuide.topAnchor, constant: -16),
            restingBottom
        ])

        // ── Scrollable Content Area ───────────
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        // ── Elements ──────────────────────────
        let title = UILabel()
        title.text = "Take It for a Spin"
        title.font = UIFont.systemFont(ofSize: 28, weight: .semibold)
        title.textColor = .label
        title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false

        let subtitle = UILabel()
        subtitle.text = "Switch to Klayboard using the 🌐 key\nif it's not already active."
        subtitle.font = UIFont.systemFont(ofSize: 15, weight: .regular)
        subtitle.textColor = OnboardingConstants.subtleText
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0
        subtitle.translatesAutoresizingMaskIntoConstraints = false

        // ── Text field to try typing ──────────
        textView.font = UIFont.systemFont(ofSize: 17, weight: .regular)
        textView.backgroundColor = UIColor.secondarySystemGroupedBackground
        textView.layer.cornerRadius = 12
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        textView.text = ""
        textView.tintColor = OnboardingConstants.warmAccent
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.delegate = self

        // Placeholder
        let placeholder = UILabel()
        placeholder.text = "Try typing here…"
        placeholder.font = UIFont.systemFont(ofSize: 17, weight: .regular)
        placeholder.textColor = UIColor.placeholderText
        placeholder.tag = 999
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        textView.addSubview(placeholder)
        NSLayoutConstraint.activate([
            placeholder.topAnchor.constraint(equalTo: textView.topAnchor, constant: 12),
            placeholder.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: 16)
        ])

        // ── Mini challenges ───────────────────
        let challengeTitle = UILabel()
        challengeTitle.text = "Try these:"
        challengeTitle.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        challengeTitle.textColor = .label
        challengeTitle.translatesAutoresizingMaskIntoConstraints = false

        let challengeStack = UIStackView()
        challengeStack.axis = .vertical
        challengeStack.spacing = 8
        challengeStack.translatesAutoresizingMaskIntoConstraints = false

        for (t, hint) in challenges {
            let row = makeChallengeRow(title: t, hint: hint)
            challengeStack.addArrangedSubview(row)
        }

        contentView.addSubview(title)
        contentView.addSubview(subtitle)
        contentView.addSubview(textView)
        contentView.addSubview(challengeTitle)
        contentView.addSubview(challengeStack)

        NSLayoutConstraint.activate([
            // Scroll View bounds
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: doneButton.topAnchor, constant: -16),

            // Content View bounds
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),

            // Inner elements
            title.topAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.topAnchor, constant: 32),
            title.centerXAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.centerXAnchor),

            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            subtitle.centerXAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.centerXAnchor),
            subtitle.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            subtitle.trailingAnchor.constraint(lessThanOrEqualTo: contentView.safeAreaLayoutGuide.trailingAnchor, constant: -32),

            textView.topAnchor.constraint(equalTo: subtitle.bottomAnchor, constant: 20),
            textView.leadingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            textView.trailingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            textView.heightAnchor.constraint(equalToConstant: 100),

            challengeTitle.topAnchor.constraint(equalTo: textView.bottomAnchor, constant: 20),
            challengeTitle.leadingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.leadingAnchor, constant: 24),

            challengeStack.topAnchor.constraint(equalTo: challengeTitle.bottomAnchor, constant: 10),
            challengeStack.leadingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            challengeStack.trailingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            challengeStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Auto-focus the text view so the keyboard appears
        textView.becomeFirstResponder()
    }

    // ── Keyboard Avoidance ────────────────────

    private func setupKeyboardObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardDidHideChallenge), name: UIResponder.keyboardDidHideNotification, object: nil)
    }

    /// Layout follows view.keyboardLayoutGuide; this only scrolls so the
    /// challenges stay visible above the keyboard.
    @objc private func keyboardWillShow(notification: NSNotification) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.view.layoutIfNeeded()
            let bottomOffset = CGPoint(x: 0, y: max(0, self.scrollView.contentSize.height - self.scrollView.bounds.height))
            self.scrollView.setContentOffset(bottomOffset, animated: true)
        }
    }

    // ── Challenges Logic ──────────────────────

    private func makeChallengeRow(title: String, hint: String) -> UIView {
        let container = UIView()

        let circle = UILabel()
        circle.text = "○"
        circle.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        circle.textColor = OnboardingConstants.warmAccent
        circle.translatesAutoresizingMaskIntoConstraints = false
        challengeLabels.append(circle)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let hintLabel = UILabel()
        hintLabel.text = hint
        hintLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        hintLabel.textColor = OnboardingConstants.subtleText
        hintLabel.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(circle)
        container.addSubview(titleLabel)
        container.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            circle.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            circle.topAnchor.constraint(equalTo: container.topAnchor, constant: 1),
            circle.widthAnchor.constraint(equalToConstant: 20),

            titleLabel.leadingAnchor.constraint(equalTo: circle.trailingAnchor, constant: 8),
            titleLabel.topAnchor.constraint(equalTo: container.topAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor),

            hintLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            hintLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            hintLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            hintLabel.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        return container
    }

    /// Check typed text for challenge completion
    private func checkChallenges() {
        let text = textView.text ?? ""

        // Challenge 1: typed anything
        if !text.isEmpty && challengeLabels.count > 0 {
            challengeLabels[0].text = "●"
        }

        // Challenge 2: contains "!"
        if text.contains("!") && challengeLabels.count > 1 {
            challengeLabels[1].text = "●"
        }

        // Challenge 3: contains an accented e (any case)
        if challengeLabels.count > 2,
           text.range(of: "[éèêëēėęÉÈÊËĒĖĘ]", options: .regularExpression) != nil {
            challengeLabels[2].text = "●"
        }

        // Challenge 4: contains an emoji
        if challengeLabels.count > 3,
           text.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation || ($0.properties.isEmoji && $0.value >= 0x1F300) }) {
            challengeLabels[3].text = "●"
        }

        // Challenge 5: cursor trackpad (set by selection tracking)
        if cursorChallengeDone && challengeLabels.count > 4 {
            challengeLabels[4].text = "●"
        }

        // Challenge 6: keyboard was dismissed via swipe-up
        if keyboardDismissed && challengeLabels.count > 5 {
            challengeLabels[5].text = "●"
        }
    }

    @objc private func keyboardDidHideChallenge() {
        // Only count it if the text view was our first responder (not page transitions)
        if !textView.isFirstResponder && !(textView.text ?? "").isEmpty {
            keyboardDismissed = true
            checkChallenges()
        }
    }

    @objc private func didTapBackground() {
        // Re-show the keyboard if it was dismissed
        if !textView.isFirstResponder {
            textView.becomeFirstResponder()
        }
    }

    @objc private func didTapDone() { delegate?.onboardingComplete() }
}

extension TryItPage: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        // Hide placeholder
        if let placeholder = textView.viewWithTag(999) {
            placeholder.isHidden = !textView.text.isEmpty
        }
        // Text mutated: reset the trackpad-detection counter.
        lastTextSnapshot = textView.text ?? ""
        selectionMovesWithoutTextChange = 0
        checkChallenges()
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        guard !cursorChallengeDone else { return }
        let text = textView.text ?? ""
        guard !text.isEmpty else { return }

        // A trackpad drag produces a run of selection changes with the text
        // untouched; a single tap produces one. Four in a row is a drag.
        if text == lastTextSnapshot {
            selectionMovesWithoutTextChange += 1
            if selectionMovesWithoutTextChange >= 4 {
                cursorChallengeDone = true
                checkChallenges()
            }
        } else {
            lastTextSnapshot = text
            selectionMovesWithoutTextChange = 0
        }
    }
}
