// OnboardingInstallPage.swift
// Page 2: steps to add the keyboard, with a live enabled check.

import UIKit

// ══════════════════════════════════════════════════════
// MARK: - PAGE 2: Install the Keyboard
// ══════════════════════════════════════════════════════

final class InstallPage: UIViewController {

    weak var delegate: OnboardingPageDelegate?
    private let statusLabel = UILabel()
    private let continueButton = makePrimaryButton(title: "Next")
    private let openSettingsButton = makePrimaryButton(title: "Open Settings")
    /// Which button is filled; nil until the first status update.
    private var nextIsPrimary: Bool?
    private var checkTimer: Timer?
    private var hasVisitedSettings = false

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
        title.text = "Enable Klayboard"
        title.font = UIFont.systemFont(ofSize: 28, weight: .semibold)
        title.textColor = .label
        title.textAlignment = .center

        let subtitle = UILabel()
        subtitle.text = "Follow these steps to add Klayboard\nas your keyboard."
        subtitle.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        subtitle.textColor = OnboardingConstants.subtleText
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0

        // ── Steps card ────────────────────────
        let stepsCard = makeStepsCard()

        // ── Open Settings button ──────────────
        openSettingsButton.addTarget(self, action: #selector(didTapOpenSettings), for: .touchUpInside)

        // ── Status indicator ──────────────────
        statusLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        updateStatus()

        // ── Continue ──────────────────────────
        continueButton.addTarget(self, action: #selector(didTapContinue), for: .touchUpInside)

        // ── Layout ────────────────────────────
        let topStack = UIStackView(arrangedSubviews: [title, subtitle])
        topStack.axis = .vertical
        topStack.spacing = 8
        topStack.alignment = .center
        topStack.translatesAutoresizingMaskIntoConstraints = false

        let bottomStack = UIStackView(arrangedSubviews: [openSettingsButton, statusLabel, continueButton])
        bottomStack.axis = .vertical
        bottomStack.spacing = 14
        bottomStack.alignment = .center
        bottomStack.translatesAutoresizingMaskIntoConstraints = false
        // Title and steps scroll; the buttons stay pinned at the bottom.
        // Both iPhone Duo screens are under 680pt tall, and the outer
        // screen's side bar narrows the card, so the steps don't always fit.
        let scrollView = UIScrollView()
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(topStack)
        scrollView.addSubview(stepsCard)

        view.addSubview(scrollView)
        view.addSubview(bottomStack)

        let content = scrollView.contentLayoutGuide

        NSLayoutConstraint.activate([
            // Centered stacks don't limit a label's width: without this the
            // hint runs off both edges on narrow screens instead of wrapping.
            statusLabel.widthAnchor.constraint(
                lessThanOrEqualTo: view.safeAreaLayoutGuide.widthAnchor, constant: -64),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomStack.topAnchor, constant: -16),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            topStack.topAnchor.constraint(equalTo: content.topAnchor, constant: 40),
            topStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            topStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -32),

            stepsCard.topAnchor.constraint(equalTo: topStack.bottomAnchor, constant: 28),
            stepsCard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            stepsCard.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            stepsCard.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),

            openSettingsButton.widthAnchor.constraint(equalToConstant: 260),
            openSettingsButton.heightAnchor.constraint(equalToConstant: 50),
            continueButton.widthAnchor.constraint(equalToConstant: 260),
            continueButton.heightAnchor.constraint(equalToConstant: 50),

            bottomStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60),
            bottomStack.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateStatus()
        // Poll for keyboard activation (fires if user types with Klay elsewhere)
        checkTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateStatus()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        checkTimer?.invalidate()
        checkTimer = nil
    }

    private func makeStepsCard() -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor.secondarySystemGroupedBackground
        card.layer.cornerRadius = 14
        card.translatesAutoresizingMaskIntoConstraints = false

        let steps = [
            ("1", "Open Settings"),
            ("2", "General → Keyboard"),
            ("3", "Keyboards → Add New Keyboard…"),
            ("4", "Select \"Klayboard\""),
            ("5", "(Optional) Tap Klayboard → Allow Full Access")
        ]

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        for (num, text) in steps {
            let row = makeStepRow(number: num, text: text)
            stack.addArrangedSubview(row)
        }

        // Full Access scope note. Without the grant the extension loses the
        // App Group, so the container app's settings can't reach it either.
        let fullAccessNote = UILabel()
        fullAccessNote.text = "Full Access is optional — Klayboard types without it. Granting it unlocks clipboard history, copy/paste keys, haptics, and your settings from this app (layouts, macros, per-key changes). Klayboard has no network code; nothing you type leaves this device."
        fullAccessNote.font = UIFont.systemFont(ofSize: 14, weight: .regular)
        fullAccessNote.textColor = OnboardingConstants.subtleText
        fullAccessNote.numberOfLines = 0
        stack.addArrangedSubview(fullAccessNote)
        stack.setCustomSpacing(16, after: stack.arrangedSubviews[steps.count - 1])

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18)
        ])

        return card
    }

    private func makeStepRow(number: String, text: String) -> UIView {
        let container = UIView()

        let badge = UILabel()
        badge.text = number
        badge.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        badge.textColor = .onBronze
        badge.textAlignment = .center
        badge.backgroundColor = OnboardingConstants.warmAccent
        badge.layer.cornerRadius = 12
        badge.layer.masksToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        label.textColor = .label
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.8
        // Wraps rather than truncates when the card is narrow (e.g. beside
        // the iPhone Duo outer screen's side bar).
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(badge)
        container.addSubview(label)

        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            badge.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 24),
            badge.heightAnchor.constraint(equalToConstant: 24),

            label.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            label.topAnchor.constraint(greaterThanOrEqualTo: container.topAnchor),

            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 28),
            {
                // Hug the content: 28pt unless the label wraps.
                let hug = container.heightAnchor.constraint(equalToConstant: 28)
                hug.priority = .defaultLow
                return hug
            }()
        ])

        return container
    }

    private func isKeyboardActivated() -> Bool {
        let defaults = UserDefaults(suiteName: AppConstants.appGroupID)
        return defaults?.object(forKey: OnboardingConstants.keyboardActivatedKey) != nil
    }

    private func updateStatus() {
        // One filled button at a time: Open Settings until the user has
        // been there (or the keyboard is known to be on), then Next.
        // Restyled only on change: this runs every second, and replacing a
        // button's configuration mid-press would cancel its highlight.
        let settingsDone = isKeyboardActivated() || hasVisitedSettings
        if settingsDone != nextIsPrimary {
            nextIsPrimary = settingsDone
            setOnboardingButton(openSettingsButton, primary: !settingsDone)
            setOnboardingButton(continueButton, primary: settingsDone)
        }

        if isKeyboardActivated() {
            // Best case: the extension has actually loaded. Note: this flag
            // is written through the App Group, so it only ever fires for
            // users who granted Full Access. Users who declined land on the
            // hasVisitedSettings branch below — expected, not a bug.
            statusLabel.text = "✓ Klayboard is enabled and ready"
            // systemGreen is ~2:1 on the pale slate background; this green is
            // 4.5:1 or better in light mode.
            statusLabel.textColor = UIColor { $0.userInterfaceStyle == .dark
                ? .systemGreen
                : UIColor(red: 0.12, green: 0.47, blue: 0.22, alpha: 1) }
        } else if hasVisitedSettings {
            // User went to Settings and came back
            statusLabel.text = "Done adding Klayboard? Tap Next.\nYou can try it out at the end of the tour."
            statusLabel.textColor = OnboardingConstants.subtleText
        } else {
            // Initial state
            statusLabel.text = "Tap \"Open Settings\" to add Klayboard, or tap Next to look around first."
            statusLabel.textColor = OnboardingConstants.subtleText
        }
    }

    @objc private func didTapOpenSettings() {
        hasVisitedSettings = true
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        updateStatus()
    }

    @objc private func didTapContinue() {
        delegate?.onboardingAdvance()
    }
}
