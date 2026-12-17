// SettingsViewController.swift
// Container App configuration dashboard.
// Programmatic UIKit — no storyboards.

import UIKit

final class SettingsViewController: UITableViewController {

    // ── Config ───────────────────────────────
    private var config: UserConfiguration = .default

    // ── Sections ─────────────────────────────
    private enum Section: Int, CaseIterable {
        case setup
        case layout
        case keys
        case typing
        case textFields
        case appearance
        case size
        case feedback
        case macros
        case data
    }

    /// The on/off settings. The raw value is the switch's tag.
    private enum Toggle: Int {
        case haptic, sound, popups, split
        case doubleSpacePeriod, shiftAfterPeriod
        case numberPad, returnLabel
    }

    private enum Row {
        case openSettings
        case layout(LayoutID)
        case altScheme(AltScheme)
        case customizeKeys
        case toggle(Toggle)
        case longPress
        case theme
        case rowMode
        case keyHeight
        case splitGap
        case macro(Int)
        case addMacro
        case clearClipboard
    }

    private func rows(in section: Section) -> [Row] {
        switch section {
        case .setup:      return [.openSettings]
        case .layout:     return LayoutID.defaultChoices.map { .layout($0) }
        case .keys:       return AltScheme.allCases.map { .altScheme($0) } + [.customizeKeys]
        case .typing:     return [.toggle(.doubleSpacePeriod), .toggle(.shiftAfterPeriod), .longPress]
        case .textFields: return [.toggle(.numberPad), .toggle(.returnLabel)]
        case .appearance: return [.theme, .toggle(.popups)]
        case .size:       return [.rowMode, .keyHeight, .toggle(.split), .splitGap]
        case .feedback:   return [.toggle(.haptic), .toggle(.sound)]
        case .macros:     return config.macros.indices.map { .macro($0) } + [.addMacro]
        case .data:       return [.clearClipboard]
        }
    }

    private func row(at indexPath: IndexPath) -> Row? {
        guard let section = Section(rawValue: indexPath.section) else { return nil }
        let all = rows(in: section)
        return indexPath.row < all.count ? all[indexPath.row] : nil
    }

    private func indexPath(of target: Toggle) -> IndexPath? {
        for section in Section.allCases {
            if let r = rows(in: section).firstIndex(where: {
                if case .toggle(let t) = $0 { return t == target }
                return false
            }) {
                return IndexPath(row: r, section: section.rawValue)
            }
        }
        return nil
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Lifecycle
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Klayboard"
        tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.register(SliderCell.self, forCellReuseIdentifier: "slider")
        tableView.register(SegmentedCell.self, forCellReuseIdentifier: "segmented")
        config = UserConfiguration.load()

        setupHeaderView()

        // The keyboard adds clipboard items while the app is in the background.
        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshClipboardRow),
            name: UIApplication.willEnterForegroundNotification, object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshClipboardRow()
    }

    @objc private func refreshClipboardRow() {
        guard isViewLoaded else { return }
        tableView.reloadSections(IndexSet(integer: Section.data.rawValue), with: .none)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Header UI
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func setupHeaderView() {
        let headerView = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 110))

        let titleLabel = UILabel()
        titleLabel.text = "KLAYBOARD"
        titleLabel.font = .systemFont(ofSize: 34, weight: .semibold)
        titleLabel.textColor = .tintColor // AccentColor, terracotta
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = UILabel()
        subtitleLabel.text = "A power-user's customizable keyboard"
        subtitleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        headerView.addSubview(titleLabel)
        headerView.addSubview(subtitleLabel)

        // Center within the safe area: a side bar (iPhone Duo outer screen)
        // insets one edge only, so the view's center is off to one side.
        let safe = headerView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: headerView.centerYAnchor, constant: 4),
            subtitleLabel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: safe.leadingAnchor, constant: 16),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: safe.trailingAnchor, constant: -16)
        ])
        subtitleLabel.adjustsFontSizeToFitWidth = true
        subtitleLabel.minimumScaleFactor = 0.8

        tableView.tableHeaderView = headerView
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Table View Data Source
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let s = Section(rawValue: section) else { return 0 }
        return rows(in: s).count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let s = Section(rawValue: section) else { return nil }
        switch s {
        case .setup:      return "Setup"
        case .layout:     return "Default Layout"
        case .keys:       return "Swipe-Down Symbols"
        case .typing:     return "Typing"
        case .textFields: return "Text Fields"
        case .appearance: return "Appearance"
        case .size:       return "Size"
        case .feedback:   return "Feedback"
        case .macros:     return "Text Expansion Macros"
        case .data:       return "Data & Privacy"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard let s = Section(rawValue: section) else { return nil }
        switch s {
        case .setup:
            return "Go to Settings → General → Keyboard → Keyboards → Add New Keyboard → Klayboard, then turn on Allow Full Access so the keyboard can read these settings, your macros and your custom keys."
        case .layout:
            return "The layout the keyboard opens with. While typing, the last key in the tools row switches between Standard, Coding and Markdown."
        case .keys:
            return "Swipe down on a key to type the small symbol in its corner. Customize Keys changes what individual keys type on your default layout."
        case .typing:
            return "Tap space twice after a word to type a period and a space. Capitalize After Period then turns on Shift for the next letter. Long Press sets how long you hold a key to open its accents."
        case .textFields:
            return "Number and verification-code fields open the number pad, and ABC switches to letters. (Phone fields always use the iOS keypad.) In any field, tap 123 for the number pad or swipe down on it for symbols. The return key shows what the field does, such as Send, Search or Go."
        case .appearance:
            return "Automatic follows your iPhone's appearance, and goes dark when an app asks for a dark keyboard."
        case .size:
            return "5 Rows hides the tools row; tap the ≡ key on the keyboard to show it. Split Keyboard divides the keys into two halves when the keyboard is very wide, such as on an unfolded iPhone Duo. Gap sets the space between them: less brings the halves closer and makes the keys wider."
        case .data:
            return "Klayboard operates entirely on-device and never requests network access."
        case .feedback, .macros:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let row = row(at: indexPath) else { return plainCell(for: indexPath) }

        switch row {
        case .openSettings:
            let cell = plainCell(for: indexPath)
            cell.textLabel?.text = "Open Keyboard Settings"
            cell.imageView?.image = Self.rowIcon("gearshape.fill")
            cell.imageView?.tintColor = .secondaryLabel
            cell.accessoryType = .disclosureIndicator
            return cell

        case .layout(let id):
            let cell = plainCell(for: indexPath)
            cell.textLabel?.text = displayName(for: id)
            cell.accessoryType = (config.activeLayoutID == id) ? .checkmark : .none
            switch id {
            case .coding:   cell.imageView?.image = Self.rowIcon("chevron.left.forwardslash.chevron.right")
            case .markdown: cell.imageView?.image = Self.rowIcon("textformat")
            default:        cell.imageView?.image = Self.rowIcon("keyboard")
            }
            cell.imageView?.tintColor = .secondaryLabel
            return cell

        case .altScheme(let scheme):
            return altSchemeCell(for: scheme, in: tableView)

        case .customizeKeys:
            let cell = valueCell()
            cell.textLabel?.text = "Customize Keys"
            let count = config.overrides.filter { $0.applies(to: config.activeLayoutID) }.count
            cell.detailTextLabel?.text = count == 0 ? nil : "\(count) changed"
            cell.imageView?.image = Self.rowIcon("keyboard.badge.ellipsis")
            cell.imageView?.tintColor = .secondaryLabel
            cell.accessoryType = .disclosureIndicator
            return cell

        case .toggle(let toggle):
            return switchCell(for: toggle, at: indexPath)

        case .longPress:
            let cell = tableView.dequeueReusableCell(withIdentifier: "slider", for: indexPath) as! SliderCell
            cell.configure(
                title: "Long Press",
                value: Float(config.longPressDuration),
                min: 0.15, max: 0.8,
                valueString: String(format: "%.2fs", config.longPressDuration)
            )
            cell.setEnabled(true)
            cell.onValueChanged = { [weak self] val in
                self?.config.longPressDuration = Double(val)
                self?.saveConfig()
                cell.updateValueLabel(String(format: "%.2fs", val))
            }
            return cell

        case .theme:
            let cell = tableView.dequeueReusableCell(withIdentifier: "segmented", for: indexPath) as! SegmentedCell
            let themes = KeyboardTheme.allCases
            cell.configure(title: "Theme", options: themes.map(\.displayName),
                           selected: themes.firstIndex(of: config.theme) ?? 0)
            cell.onChange = { [weak self] index in
                self?.config.theme = themes[index]
                self?.saveConfig()
            }
            return cell

        case .rowMode:
            let cell = tableView.dequeueReusableCell(withIdentifier: "segmented", for: indexPath) as! SegmentedCell
            let modes: [RowMode] = [.fiveRows, .sixRows]
            cell.configure(title: "Rows", options: ["5 Rows", "6 Rows"],
                           selected: modes.firstIndex(of: config.rowMode) ?? 1)
            cell.onChange = { [weak self] index in
                self?.config.rowMode = modes[index]
                self?.saveConfig()
            }
            return cell

        case .keyHeight:
            let cell = tableView.dequeueReusableCell(withIdentifier: "slider", for: indexPath) as! SliderCell
            cell.configure(
                title: "Key Height",
                value: Float(config.height.scaleFactor),
                min: 0.75, max: 1.4,
                valueString: String(format: "%.0f%%", config.height.scaleFactor * 100)
            )
            cell.setEnabled(true)
            cell.onValueChanged = { [weak self] val in
                self?.config.height.scaleFactor = CGFloat(val)
                self?.saveConfig()
                cell.updateValueLabel(String(format: "%.0f%%", val * 100))
            }
            return cell

        case .splitGap:
            let cell = tableView.dequeueReusableCell(withIdentifier: "slider", for: indexPath) as! SliderCell
            let range = UserConfiguration.splitGapRange
            cell.configure(
                title: "Gap",
                value: Float(config.splitGap),
                min: Float(range.lowerBound), max: Float(range.upperBound),
                valueString: String(format: "%.0f%%", config.splitGap * 100)
            )
            cell.setEnabled(config.splitsOnWideScreens)
            cell.onValueChanged = { [weak self] val in
                self?.config.splitGap = Double(val)
                self?.saveConfig()
                cell.updateValueLabel(String(format: "%.0f%%", val * 100))
            }
            return cell

        case .macro(let index):
            let cell = plainCell(for: indexPath)
            let macro = config.macros[index]

            // Use a monospaced font for the trigger to make it look like code
            let attrStr = NSMutableAttributedString(string: "\(macro.trigger)  →  \(macro.expansion.prefix(30))")
            attrStr.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: 15, weight: .semibold), range: NSRange(location: 0, length: (macro.trigger as NSString).length))
            attrStr.addAttribute(.foregroundColor, value: macro.isEnabled ? UIColor.label : .secondaryLabel,
                                 range: NSRange(location: 0, length: attrStr.length))
            if !macro.isEnabled {
                // Said in words, not only by the dimmed colour.
                attrStr.append(NSAttributedString(string: "  Off", attributes: [
                    .font: UIFont.systemFont(ofSize: 15, weight: .medium),
                    .foregroundColor: UIColor.secondaryLabel]))
            }

            cell.textLabel?.attributedText = attrStr
            cell.imageView?.image = Self.rowIcon("bolt.fill")
            cell.imageView?.tintColor = .secondaryLabel
            cell.accessoryType = .disclosureIndicator
            return cell

        case .addMacro:
            let cell = plainCell(for: indexPath)
            cell.textLabel?.text = "Add Macro"
            cell.textLabel?.textColor = .tintColor
            cell.imageView?.image = Self.rowIcon("plus.circle.fill")
            cell.imageView?.tintColor = nil // inherits the accent, dimming with it
            return cell

        case .clearClipboard:
            let cell = plainCell(for: indexPath)
            let count = storedClipboardItemCount()
            if count > 0 {
                cell.textLabel?.text = "Clear Clipboard History (\(count))"
                cell.textLabel?.textColor = .destructiveText
                cell.imageView?.tintColor = .destructiveText
            } else {
                // Also what the row turns into after a clear, so the user
                // can see it worked.
                cell.textLabel?.text = "Clipboard History Is Empty"
                cell.textLabel?.textColor = .secondaryLabel
                cell.imageView?.tintColor = .secondaryLabel
                cell.selectionStyle = .none
            }
            cell.imageView?.image = Self.rowIcon("trash.fill")
            return cell
        }
    }

    /// Dequeues a basic cell with everything a previous row may have set
    /// cleared. Rows here add switches, attributed text and selection
    /// styles; without this a reused cell carries them into the wrong row.
    private func plainCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        cell.textLabel?.attributedText = nil
        cell.textLabel?.text = nil
        cell.textLabel?.textColor = .label
        cell.imageView?.image = nil
        cell.accessoryView = nil
        cell.accessoryType = .none
        cell.selectionStyle = .default
        return cell
    }

    /// A cell with a value on the trailing side (`.value1`). Manual
    /// dequeue, because a registered class always gets the default style.
    private func valueCell() -> UITableViewCell {
        let reuseID = "valueCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: reuseID)
            ?? UITableViewCell(style: .value1, reuseIdentifier: reuseID)
        cell.textLabel?.textColor = .label
        cell.detailTextLabel?.textColor = .secondaryLabel
        return cell
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Switch Cells
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func switchCell(for toggle: Toggle, at indexPath: IndexPath) -> UITableViewCell {
        let cell = plainCell(for: indexPath)
        cell.selectionStyle = .none

        let title: String
        let icon: String
        let isOn: Bool
        var isEnabled = true
        switch toggle {
        case .haptic:
            (title, icon, isOn) = ("Haptic Feedback", "hand.tap.fill", config.hapticFeedbackEnabled)
        case .sound:
            (title, icon, isOn) = ("Sound Feedback", "speaker.wave.2.fill", config.soundFeedbackEnabled)
        case .popups:
            (title, icon, isOn) = ("Key Popups", "character.textbox", config.showKeyPopups)
        case .split:
            (title, icon, isOn) = ("Split Keyboard", "rectangle.split.2x1", config.splitsOnWideScreens)
        case .doubleSpacePeriod:
            (title, icon, isOn) = ("Double-Space Period", "space", config.typesPeriodOnDoubleSpace)
        case .shiftAfterPeriod:
            (title, icon, isOn) = ("Capitalize After Period", "shift", config.shiftsAfterPeriod)
            // Applies only after the double-space period.
            isEnabled = config.typesPeriodOnDoubleSpace
        case .numberPad:
            (title, icon, isOn) = ("Number Pad for Numbers", "circle.grid.3x3", config.opensNumberPadInNumberFields)
        case .returnLabel:
            (title, icon, isOn) = ("Return Key Matches Field", "return", config.returnKeyFollowsField)
        }

        cell.textLabel?.text = title
        cell.textLabel?.textColor = isEnabled ? .label : .tertiaryLabel
        cell.imageView?.image = Self.rowIcon(icon)
        cell.imageView?.tintColor = isEnabled ? .secondaryLabel : .tertiaryLabel

        let sw = UISwitch()
        sw.isOn = isOn
        sw.isEnabled = isEnabled
        sw.tag = toggle.rawValue
        sw.addTarget(self, action: #selector(toggleChanged(_:)), for: .valueChanged)
        cell.accessoryView = sw
        return cell
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Alt Scheme Cells
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// A two-line cell (name and description) for one alt-character
    /// scheme. Tapping it selects the scheme.
    private func altSchemeCell(for scheme: AltScheme, in tableView: UITableView) -> UITableViewCell {
        // Manual dequeue because UITableView.register always returns .default style.
        let reuseID = "schemeCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: reuseID)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: reuseID)

        let isSelected = (config.altScheme == scheme)

        cell.textLabel?.text = displayName(for: scheme)
        cell.textLabel?.textColor = .label
        cell.textLabel?.font = .systemFont(ofSize: 17, weight: isSelected ? .semibold : .regular)

        cell.detailTextLabel?.text = subtitle(for: scheme)
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.detailTextLabel?.font = .systemFont(ofSize: 13, weight: .regular)

        let iconName = isSelected ? "checkmark.circle.fill" : "circle"
        cell.imageView?.image = Self.rowIcon(iconName, pointSize: 22)
        cell.imageView?.tintColor = isSelected ? nil : .systemGray3 // nil inherits the accent
        cell.accessoryType = .none
        cell.accessibilityTraits = isSelected ? [.button, .selected] : .button

        return cell
    }

    /// Display name for an alt-character scheme.
    private func displayName(for scheme: AltScheme) -> String {
        switch scheme {
        case .familiar: return "Familiar"
        case .grouped:  return "Grouped"
        }
    }

    /// Descriptive subtitle shown below the scheme name.
    private func subtitle(for scheme: AltScheme) -> String {
        switch scheme {
        case .familiar: return "US keyboard layout · writing shortcuts on home row"
        case .grouped:  return "Symbols clustered by function · math · punctuation · brackets"
        }
    }

    private func displayName(for id: LayoutID) -> String {
        switch id {
        case .standard: return "Standard"
        case .coding:   return "Coding"
        case .markdown: return "Markdown"
        case .symbols:  return "Symbols"
        case .numpad:   return "Number Pad"
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Selection
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let row = row(at: indexPath) else { return }

        switch row {
        case .openSettings:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }

        case .layout(let id):
            config.activeLayoutID = id
            saveConfig()
            // Customize Keys edits the default layout, so its count follows.
            tableView.reloadSections(IndexSet([Section.layout.rawValue, Section.keys.rawValue]), with: .none)

        case .altScheme(let scheme):
            guard config.altScheme != scheme else { return }
            config.altScheme = scheme
            saveConfig()
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)

        case .customizeKeys:
            let vc = KeyCustomizationViewController()
            vc.config = config
            vc.layoutID = config.activeLayoutID
            vc.delegate = self
            navigationController?.pushViewController(vc, animated: true)

        case .macro(let index):
            showEditMacro(at: index)

        case .addMacro:
            showAddMacro()

        case .clearClipboard:
            let count = storedClipboardItemCount()
            guard count > 0 else { return }
            let alert = UIAlertController(
                title: "Clear Clipboard History?",
                message: "Deletes the \(count) item\(count == 1 ? "" : "s") Klayboard has saved. This can't be undone.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Clear History", style: .destructive) { [weak self] _ in
                UserDefaults(suiteName: AppConstants.appGroupID)?
                    .removeObject(forKey: AppConstants.clipboardHistoryKey)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                self?.tableView.reloadRows(at: [indexPath], with: .fade)
            })
            present(alert, animated: true)

        case .toggle, .longPress, .theme, .rowMode, .keyHeight, .splitGap:
            break
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Editing Support
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        if case .macro = row(at: indexPath) { return true }
        return false
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, indexPath.row < config.macros.count else { return }
        let macro = config.macros[indexPath.row]
        let alert = UIAlertController(
            title: "Delete macro \u{201C}\(macro.trigger)\u{201D}?",
            message: "Typing \(macro.trigger) will no longer insert its expansion. This can't be undone.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            tableView.setEditing(false, animated: true)
        })
        alert.addAction(UIAlertAction(title: "Delete Macro", style: .destructive) { [weak self] _ in
            guard let self = self,
                  let row = self.config.macros.firstIndex(where: { $0.id == macro.id }) else { return }
            self.config.macros.remove(at: row)
            self.saveConfig()
            tableView.deleteRows(at: [IndexPath(row: row, section: indexPath.section)], with: .automatic)
        })
        present(alert, animated: true)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Toggle Switches
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    @objc private func toggleChanged(_ sender: UISwitch) {
        guard let toggle = Toggle(rawValue: sender.tag) else { return }
        switch toggle {
        case .haptic:            config.hapticFeedbackEnabled = sender.isOn
        case .sound:             config.soundFeedbackEnabled = sender.isOn
        case .popups:            config.showKeyPopups = sender.isOn
        case .split:             config.splitsOnWideScreens = sender.isOn
        case .doubleSpacePeriod: config.typesPeriodOnDoubleSpace = sender.isOn
        case .shiftAfterPeriod:  config.shiftsAfterPeriod = sender.isOn
        case .numberPad:         config.opensNumberPadInNumberFields = sender.isOn
        case .returnLabel:       config.returnKeyFollowsField = sender.isOn
        }
        saveConfig()

        // Rows that only apply while this switch is on.
        switch toggle {
        case .split:
            if let switchRow = indexPath(of: .split) {
                let gapRow = IndexPath(row: switchRow.row + 1, section: switchRow.section)
                tableView.reloadRows(at: [gapRow], with: .none)
            }
        case .doubleSpacePeriod:
            if let shiftRow = indexPath(of: .shiftAfterPeriod) {
                tableView.reloadRows(at: [shiftRow], with: .none)
            }
        default:
            break
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Macro Editing
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func showAddMacro() {
        let sheet = MacroEditorViewController.sheet(macro: nil, existing: config.macros) { [weak self] macro in
            guard let self = self else { return }
            self.config.macros.append(macro)
            self.saveConfig()
            self.tableView.reloadSections(IndexSet(integer: Section.macros.rawValue), with: .automatic)
        }
        present(sheet, animated: true)
    }

    private func showEditMacro(at index: Int) {
        let original = config.macros[index]
        let sheet = MacroEditorViewController.sheet(macro: original, existing: config.macros) { [weak self] macro in
            guard let self = self,
                  let i = self.config.macros.firstIndex(where: { $0.id == original.id }) else { return }
            self.config.macros[i] = macro
            self.saveConfig()
            self.tableView.reloadSections(IndexSet(integer: Section.macros.rawValue), with: .automatic)
        }
        present(sheet, animated: true)
    }

    /// Row icons drawn centred in one fixed box, so every row's label
    /// starts at the same x whatever the symbol's own width.
    private static func rowIcon(_ name: String, pointSize: CGFloat = 17) -> UIImage? {
        let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        guard let symbol = UIImage(systemName: name, withConfiguration: config) else { return nil }
        let box = CGSize(width: 30, height: 30)
        let image = UIGraphicsImageRenderer(size: box).image { _ in
            symbol.draw(at: CGPoint(x: (box.width - symbol.size.width) / 2,
                                    y: (box.height - symbol.size.height) / 2))
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Persistence
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func saveConfig() {
        config.save()
    }

    /// Items the keyboard has saved to clipboard history (stored as a JSON
    /// array of strings by ClipboardHistory).
    private func storedClipboardItemCount() -> Int {
        guard let data = UserDefaults(suiteName: AppConstants.appGroupID)?
                .data(forKey: AppConstants.clipboardHistoryKey),
              let items = try? JSONDecoder().decode([String].self, from: data) else { return 0 }
        return items.count
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - KeyCustomizationDelegate
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

extension SettingsViewController: KeyCustomizationDelegate {
    func keyCustomization(didUpdate overrides: [UserOverride]) {
        config.overrides = overrides
        // Refresh the "changed" count on the Customize Keys row.
        tableView.reloadSections(IndexSet(integer: Section.keys.rawValue), with: .none)
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Slider Cell
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

final class SliderCell: UITableViewCell {
    private let titleLabel = UILabel()
    private let slider = UISlider()
    private let valueLabel = UILabel()
    var onValueChanged: ((Float) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none

        // 1. Title on the left
        titleLabel.font = .systemFont(ofSize: 17, weight: .regular)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 2. Value on the right
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 17, weight: .regular)
        valueLabel.textColor = .secondaryLabel
        valueLabel.textAlignment = .right
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        // 3. Slider in the middle
        slider.translatesAutoresizingMaskIntoConstraints = false
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        contentView.addSubview(titleLabel)
        contentView.addSubview(slider)
        contentView.addSubview(valueLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleLabel.widthAnchor.constraint(equalToConstant: 90),

            slider.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 8),
            slider.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            valueLabel.leadingAnchor.constraint(equalTo: slider.trailingAnchor, constant: 12),
            valueLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            valueLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            valueLabel.widthAnchor.constraint(equalToConstant: 55)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(title: String, value: Float, min: Float, max: Float, valueString: String) {
        titleLabel.text = title
        slider.minimumValue = min
        slider.maximumValue = max
        slider.value = value
        valueLabel.text = valueString
    }

    func updateValueLabel(_ text: String) {
        valueLabel.text = text
    }

    /// Dims the whole row when the setting it controls is inactive.
    func setEnabled(_ enabled: Bool) {
        slider.isEnabled = enabled
        titleLabel.textColor = enabled ? .label : .tertiaryLabel
        valueLabel.textColor = enabled ? .secondaryLabel : .tertiaryLabel
    }

    @objc private func sliderChanged() {
        onValueChanged?(slider.value)
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Segmented Cell
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// A title on the leading side and a segmented control on the trailing
/// side, for a choice between two or three options.
final class SegmentedCell: UITableViewCell {
    private let titleLabel = UILabel()
    private let control = UISegmentedControl()
    var onChange: ((Int) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none

        titleLabel.font = .systemFont(ofSize: 17, weight: .regular)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        control.translatesAutoresizingMaskIntoConstraints = false
        control.addTarget(self, action: #selector(changed), for: .valueChanged)

        contentView.addSubview(titleLabel)
        contentView.addSubview(control)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            control.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 12),
            control.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            control.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            control.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 8),
            control.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(title: String, options: [String], selected: Int) {
        titleLabel.text = title
        control.accessibilityLabel = title
        control.removeAllSegments()
        for (i, option) in options.enumerated() {
            control.insertSegment(withTitle: option, at: i, animated: false)
        }
        control.selectedSegmentIndex = selected
    }

    @objc private func changed() {
        onChange?(control.selectedSegmentIndex)
    }
}
