// OnboardingWelcomePage.swift
// Page 1: welcome and philosophy.

import UIKit

// ══════════════════════════════════════════════════════
// MARK: - PAGE 1: Welcome
// ══════════════════════════════════════════════════════

final class WelcomePage: UIViewController {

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
