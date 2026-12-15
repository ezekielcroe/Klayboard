// OnboardingViewController.swift
// First-launch onboarding flow for Klay keyboard.
//

import UIKit

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Onboarding Constants
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

private enum OnboardingConstants {
    static let hasCompletedKey = "hasCompletedOnboarding"
    static let keyboardActivatedKey = "keyboardExtensionActivated"

    // Klay brand colors — warm, grounded stone palette
    static let stoneBackground  = UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1.0)
            : UIColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1.0)
    }
    /// The app's accent (Assets: AccentColor), terracotta. Dark enough for
    /// white button text at 4.5:1; lighter in dark mode.
    static let warmAccent       = UIColor(named: "AccentColor") ?? UIColor(red: 0.62, green: 0.42, blue: 0.24, alpha: 1.0)
    static let subtleText       = UIColor.secondaryLabel
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Main Onboarding Controller
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

final class OnboardingViewController: UIViewController {

    private let pageVC = UIPageViewController(
        transitionStyle: .scroll,
        navigationOrientation: .horizontal
    )
    private var pages: [UIViewController] = []
    private var currentIndex = 0

    // Page indicator
    private let pageControl = UIPageControl()

    // ── Lifecycle ─────────────────────────────

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = OnboardingConstants.stoneBackground

        pages = [
            WelcomePage(delegate: self),
            InstallPage(delegate: self),
            LayoutTourPage(delegate: self),
            HiddenPowersPage(delegate: self),
            TryItPage(delegate: self)
        ]

        setupPageViewController()
        setupPageControl()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .default }

    // ── Setup ─────────────────────────────────

    private func setupPageViewController() {
        addChild(pageVC)
        view.addSubview(pageVC.view)
        pageVC.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pageVC.view.topAnchor.constraint(equalTo: view.topAnchor),
            pageVC.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pageVC.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pageVC.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        pageVC.didMove(toParent: self)
        pageVC.dataSource = self
        pageVC.delegate = self
        pageVC.setViewControllers([pages[0]], direction: .forward, animated: false)
    }

    private func setupPageControl() {
        pageControl.numberOfPages = pages.count
        pageControl.currentPage = 0
        pageControl.currentPageIndicatorTintColor = OnboardingConstants.warmAccent
        pageControl.pageIndicatorTintColor = OnboardingConstants.warmAccent.withAlphaComponent(0.25)
        pageControl.isUserInteractionEnabled = false
        pageControl.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pageControl)
        NSLayoutConstraint.activate([
            pageControl.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            pageControl.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Page Navigation Delegate
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

protocol OnboardingPageDelegate: AnyObject {
    func onboardingAdvance()
    func onboardingSkip()
    func onboardingComplete()
}

extension OnboardingViewController: OnboardingPageDelegate {

    func onboardingAdvance() {
        guard currentIndex + 1 < pages.count else {
            onboardingComplete()
            return
        }
        currentIndex += 1
        pageVC.setViewControllers([pages[currentIndex]], direction: .forward, animated: true)
        pageControl.currentPage = currentIndex
    }

    func onboardingSkip() {
        onboardingComplete()
    }

    func onboardingComplete() {
        let defaults = UserDefaults(suiteName: AppConstants.appGroupID)
        defaults?.set(true, forKey: OnboardingConstants.hasCompletedKey)
        defaults?.synchronize()

        let nav = UINavigationController(rootViewController: SettingsViewController())

        guard let window = view.window else {
            present(nav, animated: true)
            return
        }

        UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: {
            window.rootViewController = nav
        })
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - UIPageViewControllerDataSource / Delegate
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

extension OnboardingViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let idx = pages.firstIndex(of: viewController), idx > 0 else { return nil }
        return pages[idx - 1]
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let idx = pages.firstIndex(of: viewController), idx + 1 < pages.count else { return nil }
        return pages[idx + 1]
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            didFinishAnimating finished: Bool,
                            previousViewControllers: [UIViewController],
                            transitionCompleted completed: Bool) {
        guard completed,
              let visible = pageViewController.viewControllers?.first,
              let idx = pages.firstIndex(of: visible) else { return }
        currentIndex = idx
        pageControl.currentPage = idx
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Static Helper: Onboarding Gate
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

extension OnboardingViewController {
    /// Returns true if onboarding has already been completed.
    static var isCompleted: Bool {
        let defaults = UserDefaults(suiteName: AppConstants.appGroupID)
        return defaults?.bool(forKey: OnboardingConstants.hasCompletedKey) ?? false
    }
}


// ══════════════════════════════════════════════════════
// MARK: - PAGE 1: Welcome
// ══════════════════════════════════════════════════════

private final class WelcomePage: UIViewController {

    weak var delegate: OnboardingPageDelegate?

    init(delegate: OnboardingPageDelegate) {
        self.delegate = delegate
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = OnboardingConstants.stoneBackground

        // ── Logo / title ──────────────────────
        let titleLabel = UILabel()
        titleLabel.text = "KLAYBOARD"
        titleLabel.font = UIFont.systemFont(ofSize: 48, weight: .semibold)
        titleLabel.textColor = OnboardingConstants.warmAccent
        titleLabel.textAlignment = .center

        let tagline = UILabel()
        tagline.text = "The keyboard that stays\nout of your way."
        tagline.font = UIFont.systemFont(ofSize: 20, weight: .medium)
        tagline.textColor = .label
        tagline.textAlignment = .center
        tagline.numberOfLines = 0

        let philosophy = UILabel()
        philosophy.text = "No autocorrect. No cloud. Nothing rewritten.\nJust your keys, your way."
        philosophy.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        philosophy.textColor = OnboardingConstants.subtleText
        philosophy.textAlignment = .center
        philosophy.numberOfLines = 0

        // ── Decorative divider ────────────────
        let divider = UIView()
        divider.backgroundColor = OnboardingConstants.warmAccent.withAlphaComponent(0.3)
        divider.translatesAutoresizingMaskIntoConstraints = false

        // ── Buttons ───────────────────────────
        let startButton = makePrimaryButton(title: "Get Started")
        startButton.addTarget(self, action: #selector(didTapStart), for: .touchUpInside)

        let skipButton = UIButton(type: .system)
        skipButton.setTitle("Skip Setup", for: .normal)
        skipButton.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .regular)
        skipButton.setTitleColor(OnboardingConstants.subtleText, for: .normal)
        skipButton.addTarget(self, action: #selector(didTapSkip), for: .touchUpInside)

        // ── Layout ────────────────────────────
        let stack = UIStackView(arrangedSubviews: [titleLabel, divider, tagline, philosophy])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false

        let buttonStack = UIStackView(arrangedSubviews: [startButton, skipButton])
        buttonStack.axis = .vertical
        buttonStack.alignment = .center
        buttonStack.spacing = 16
        buttonStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(stack)
        view.addSubview(buttonStack)

        NSLayoutConstraint.activate([
            divider.widthAnchor.constraint(equalToConstant: 40),
            divider.heightAnchor.constraint(equalToConstant: 2),

            stack.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -32),

            startButton.widthAnchor.constraint(equalToConstant: 260),
            startButton.heightAnchor.constraint(equalToConstant: 50),

            buttonStack.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            buttonStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60)
        ])
    }

    @objc private func didTapStart() { delegate?.onboardingAdvance() }
    @objc private func didTapSkip() { delegate?.onboardingSkip() }
}


// ══════════════════════════════════════════════════════
// MARK: - PAGE 2: Install the Keyboard
// ══════════════════════════════════════════════════════

private final class InstallPage: UIViewController {

    weak var delegate: OnboardingPageDelegate?
    private let statusLabel = UILabel()
    private let continueButton = makePrimaryButton(title: "Next")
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
        let openSettingsButton = makePrimaryButton(title: "Open Settings")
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
        badge.textColor = .white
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
        if isKeyboardActivated() {
            // Best case: the extension has actually loaded. Note: this flag
            // is written through the App Group, so it only ever fires for
            // users who granted Full Access. Users who declined land on the
            // hasVisitedSettings branch below — expected, not a bug.
            statusLabel.text = "✓ Klayboard is enabled and ready"
            // systemGreen is ~2:1 on the cream background; this green is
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


// ══════════════════════════════════════════════════════
// MARK: - PAGE 3: Layout Tour
// ══════════════════════════════════════════════════════

private final class LayoutTourPage: UIViewController {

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


// ══════════════════════════════════════════════════════
// MARK: - PAGE 4: Hidden Powers
// ══════════════════════════════════════════════════════

private final class HiddenPowersPage: UIViewController {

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


// ══════════════════════════════════════════════════════
// MARK: - PAGE 5: Try It (Dynamic Keyboard Avoidance)
// ══════════════════════════════════════════════════════

private final class TryItPage: UIViewController {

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


// ══════════════════════════════════════════════════════
// MARK: - Shared UI Helpers
// ══════════════════════════════════════════════════════

/// Creates a styled primary action button used across all onboarding pages.
/// Uses UIButton.Configuration for modern, built-in tap animations and alignment.
private func makePrimaryButton(title: String) -> UIButton {
    var config = UIButton.Configuration.filled()
    config.title = title
    config.baseBackgroundColor = OnboardingConstants.warmAccent
    config.baseForegroundColor = .white
    config.cornerStyle = .medium

    let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
    config.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font]))

    let button = UIButton(configuration: config)
    button.translatesAutoresizingMaskIntoConstraints = false
    return button
}
