// SettingsHomeViewController.swift
// The app's main screen: a live keyboard preview pinned above the list of
// settings, so a change shows wherever the list is scrolled to.

import UIKit

final class SettingsHomeViewController: UIViewController {

    private static let previewHeight: CGFloat = 232

    private let preview = KeyboardPreviewView()
    private let settings = SettingsViewController()
    private var previewHeight: NSLayoutConstraint!

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Klayboard"
        view.backgroundColor = .systemGroupedBackground

        addChild(settings)
        settings.onConfigChange = { [weak self] in self?.preview.show($0) }
        for subview in [settings.view!, preview] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        previewHeight = preview.heightAnchor.constraint(equalToConstant: Self.previewHeight)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: safe.topAnchor, constant: 4),
            preview.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            preview.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            previewHeight,
            settings.view.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 8),
            settings.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            settings.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settings.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        settings.didMove(toParent: self)

        updatePreviewVisibility()
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (home: SettingsHomeViewController, _: UITraitCollection) in
            home.updatePreviewVisibility()
        }
    }

    /// A phone on its side is too short for the preview and the list.
    private func updatePreviewVisibility() {
        let isShort = traitCollection.verticalSizeClass == .compact
        preview.isHidden = isShort
        previewHeight.constant = isShort ? 0 : Self.previewHeight
    }
}
