// MacroEditorViewController.swift
// Sheet for adding or editing a text-expansion macro.
//
// Two labelled fields keep Settings in view behind a sheet. Validation runs
// when a field loses focus and clears as soon as it is edited; the save
// button always works and points at whatever still needs fixing. Closing
// with unsaved changes asks first.

import UIKit

final class MacroEditorViewController: UIViewController {

    private let original: MacroDefinition?
    private let existing: [MacroDefinition]
    private let onSave: (MacroDefinition) -> Void

    private let triggerField = UITextField()
    private let expansionField = UITextField()
    private let triggerError = UILabel()
    private let expansionError = UILabel()
    private let enabledSwitch = UISwitch()

    /// - Parameters:
    ///   - macro: the macro to edit, or nil to add one.
    ///   - existing: every saved macro, for the duplicate-trigger check.
    init(macro: MacroDefinition?, existing: [MacroDefinition], onSave: @escaping (MacroDefinition) -> Void) {
        self.original = macro
        self.existing = existing
        self.onSave = onSave
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Wraps the editor in a navigation controller presented as a sheet.
    static func sheet(macro: MacroDefinition?, existing: [MacroDefinition],
                      onSave: @escaping (MacroDefinition) -> Void) -> UINavigationController {
        let editor = MacroEditorViewController(macro: macro, existing: existing, onSave: onSave)
        let nav = UINavigationController(rootViewController: editor)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        nav.presentationController?.delegate = editor
        return nav
    }

    private var isDirty: Bool {
        (triggerField.text ?? "") != (original?.trigger ?? "")
            || (expansionField.text ?? "") != (original?.expansion ?? "")
            || enabledSwitch.isOn != (original?.isEnabled ?? true)
    }

    // ── Layout ────────────────────────────────

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        title = original == nil ? "New Macro" : "Edit Macro"
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Cancel", style: .plain, target: self, action: #selector(didTapCancel))
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: original == nil ? "Add Macro" : "Save Macro", style: .done,
            target: self, action: #selector(didTapSave))

        triggerField.text = original?.trigger
        triggerField.font = .monospacedSystemFont(ofSize: 17, weight: .regular)
        expansionField.text = original?.expansion
        expansionField.font = .systemFont(ofSize: 17)

        let triggerGroup = fieldGroup(
            label: "Trigger", field: triggerField, error: triggerError,
            helper: "When you type this, Klayboard replaces it with the expansion.",
            placeholder: "@@")
        let expansionGroup = fieldGroup(
            label: "Expansion", field: expansionField, error: expansionError,
            helper: "The text that replaces the trigger.",
            placeholder: "name@example.com")

        enabledSwitch.isOn = original?.isEnabled ?? true
        enabledSwitch.addTarget(self, action: #selector(switchDidChange), for: .valueChanged)

        let stack = UIStackView(arrangedSubviews: [triggerGroup, expansionGroup, makeEnabledRow()])
        stack.axis = .vertical
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if original == nil { triggerField.becomeFirstResponder() }
    }

    private func fieldGroup(label text: String, field: UITextField, error: UILabel,
                            helper: String, placeholder: String) -> UIView {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.textColor = .secondaryLabel

        field.placeholder = placeholder   // a format hint; the label names the field
        field.accessibilityLabel = text
        field.borderStyle = .roundedRect
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.clearButtonMode = .whileEditing
        field.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        field.addTarget(self, action: #selector(fieldDidEndEditing(_:)), for: .editingDidEnd)
        field.addTarget(self, action: #selector(fieldDidChange(_:)), for: .editingChanged)
        field.delegate = self

        let helperLabel = UILabel()
        helperLabel.text = helper
        helperLabel.font = .systemFont(ofSize: 13)
        helperLabel.textColor = .secondaryLabel
        helperLabel.numberOfLines = 0

        error.font = .systemFont(ofSize: 13)
        error.textColor = .destructiveText
        error.numberOfLines = 0
        error.isHidden = true

        let group = UIStackView(arrangedSubviews: [label, field, error, helperLabel])
        group.axis = .vertical
        group.spacing = 6
        return group
    }

    /// "Active" with its switch on one row, and a line on what "off" does.
    private func makeEnabledRow() -> UIView {
        let label = UILabel()
        label.text = "Active"
        label.font = .systemFont(ofSize: 17)
        label.isAccessibilityElement = false
        enabledSwitch.accessibilityLabel = "Active"

        let row = UIStackView(arrangedSubviews: [label, enabledSwitch])
        row.alignment = .center
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true

        let helper = UILabel()
        helper.text = "When off, the trigger stays as you typed it."
        helper.font = .systemFont(ofSize: 13)
        helper.textColor = .secondaryLabel
        helper.numberOfLines = 0

        let group = UIStackView(arrangedSubviews: [row, helper])
        group.axis = .vertical
        group.spacing = 2
        return group
    }

    // ── Validation ────────────────────────────

    private func validateTrigger() -> String? {
        MacroValidation.triggerError(triggerField.text ?? "", existing: existing, editing: original?.id)
    }

    private func validateExpansion() -> String? {
        MacroValidation.expansionError(expansionField.text ?? "")
    }

    private func show(_ message: String?, in label: UILabel) {
        label.text = message
        label.isHidden = message == nil
    }

    /// First blur: show what's wrong with this field.
    @objc private func fieldDidEndEditing(_ field: UITextField) {
        if field === triggerField {
            show(validateTrigger(), in: triggerError)
        } else {
            show(validateExpansion(), in: expansionError)
        }
    }

    /// Any edit clears that field's error until it is left again.
    @objc private func fieldDidChange(_ field: UITextField) {
        show(nil, in: field === triggerField ? triggerError : expansionError)
        isModalInPresentation = isDirty
    }

    @objc private func switchDidChange() {
        isModalInPresentation = isDirty
    }

    // ── Actions ───────────────────────────────

    @objc private func didTapSave() {
        let tErr = validateTrigger()
        let eErr = validateExpansion()
        show(tErr, in: triggerError)
        show(eErr, in: expansionError)
        if tErr != nil { triggerField.becomeFirstResponder(); return }
        if eErr != nil { expansionField.becomeFirstResponder(); return }

        let trigger = triggerField.text ?? ""
        let expansion = expansionField.text ?? ""
        let isOn = enabledSwitch.isOn
        let macro = original?.replacing(trigger: trigger, expansion: expansion, isEnabled: isOn)
            ?? MacroDefinition(trigger: trigger, expansion: expansion, isEnabled: isOn)
        onSave(macro)
        dismiss(animated: true)
    }

    @objc private func didTapCancel() {
        if isDirty { confirmDiscard() } else { dismiss(animated: true) }
    }

    private func confirmDiscard() {
        let sheet = UIAlertController(
            title: original == nil ? "Discard this new macro?" : "Discard changes to \u{201C}\(original!.trigger)\u{201D}?",
            message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Keep Editing", style: .cancel))
        sheet.addAction(UIAlertAction(title: "Discard Changes", style: .destructive) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        sheet.popoverPresentationController?.barButtonItem = navigationItem.leftBarButtonItem
        present(sheet, animated: true)
    }
}

extension MacroEditorViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === triggerField {
            expansionField.becomeFirstResponder()
        } else {
            didTapSave()
        }
        return false
    }
}

extension MacroEditorViewController: UIAdaptivePresentationControllerDelegate {
    /// Swipe-down on a dirty sheet: ask instead of losing the edits.
    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        confirmDiscard()
    }
}
