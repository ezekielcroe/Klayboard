// OnboardingViewController.swift
// First-launch onboarding flow for Klay keyboard.
//

import UIKit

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

        let nav = UINavigationController(rootViewController: SettingsHomeViewController())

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
