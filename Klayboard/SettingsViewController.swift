// SettingsViewController.swift
// Container App configuration dashboard.
// Programmatic UIKit — no storyboards.

import UIKit

final class SettingsViewController: UITableViewController {

    // ── Config ───────────────────────────────
    private var config: UserConfiguration = .default

    // ── Sections ─────────────────────────────
    private enum Section: Int, CaseIterable {
        case setup = 0
        case layout
        case rows
        case wideScreen
        case height
        case keyCustomization
        case feedback
        case macros
        case data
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
        switch s {
        case .setup:            return 1
        case .layout:           return LayoutID.allCases.filter { $0 != .symbols }.count
        case .rows:             return RowMode.allCases.count
        case .wideScreen:       return 2  // split toggle, split gap slider
        case .height:           return 1
        case .keyCustomization: return AltScheme.allCases.count
        case .feedback:         return 4
        case .macros:           return config.macros.count + 1
        case .data:             return 1
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let s = Section(rawValue: section) else { return nil }
        switch s {
        case .setup:            return "Setup"
        case .layout:           return "Default Layout"
        case .rows:             return "Row Mode"
        case .wideScreen:       return "Wide Screens"
        case .height:           return "Key Height"
        case .keyCustomization: return "Key Customization"
        case .feedback:         return "Feedback"
        case .macros:           return "Text Expansion Macros"
        case .data:             return "Data & Privacy"
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard let s = Section(rawValue: section) else { return nil }
        switch s {
        case .setup:
            return "Go to Settings → General → Keyboard → Keyboards → Add New Keyboard → Klayboard."
        case .rows:
            return "5 Rows hides the utility row (cursor/clipboard). Tap the ≡ button to toggle it back temporarily."
        case .wideScreen:
            return "When the keyboard is very wide, such as on an unfolded iPhone Duo, split the keys into two halves for your thumbs. Gap sets how much empty space sits between them: less brings the halves closer and makes the keys wider."
        case .height:
            return "Adjust the height of all keys. Drag left for compact, right for taller keys."
        case .keyCustomization:
            let count = config.overrides.count
            if count > 0 {
                return "Choose which symbols appear on swipe-down. Tap ⓘ to remap individual keys. \(count) key\(count == 1 ? "" : "s") customized."
            }
            return "Choose which symbols appear on swipe-down. Tap ⓘ to remap individual keys."
        case .data:
            return "Klayboard operates entirely on-device and never requests network access."
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let section = Section(rawValue: indexPath.section) else {
            return plainCell(for: indexPath)
        }

        switch section {

        case .setup:
            let cell = plainCell(for: indexPath)
            cell.textLabel?.text = "Open Keyboard Settings"
            cell.textLabel?.textColor = .label
            cell.imageView?.image = Self.rowIcon("gearshape.fill")
            cell.imageView?.tintColor = .secondaryLabel
            cell.accessoryType = .disclosureIndicator
            return cell

        case .layout:
            let cell = plainCell(for: indexPath)
            cell.accessoryView = nil
            
            let layouts: [LayoutID] = LayoutID.allCases.filter { $0 != .symbols }
            let id = layouts[indexPath.row]
            cell.textLabel?.text = displayName(for: id)
            cell.textLabel?.textColor = .label
            cell.accessoryType = (config.activeLayoutID == id) ? .checkmark : .none
            
            // Layout Icons
            switch id {
            case .standard: cell.imageView?.image = Self.rowIcon("keyboard")
            case .coding:   cell.imageView?.image = Self.rowIcon("chevron.left.forwardslash.chevron.right")
            case .markdown: cell.imageView?.image = Self.rowIcon("textformat")
            default: break
            }
            cell.imageView?.tintColor = .secondaryLabel
            return cell

        case .wideScreen:
            if indexPath.row == 0 {
                let cell = plainCell(for: indexPath)
                cell.textLabel?.text = "Split Keyboard"
                cell.selectionStyle = .none
                cell.imageView?.image = Self.rowIcon("rectangle.split.2x1")
                cell.imageView?.tintColor = .secondaryLabel
                let sw = UISwitch()
                sw.isOn = config.splitsOnWideScreens
                sw.tag = 3
                sw.addTarget(self, action: #selector(toggleChanged(_:)), for: .valueChanged)
                cell.accessoryView = sw
                return cell
            }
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

        case .rows:
            let cell = plainCell(for: indexPath)
            let mode = RowMode.allCases[indexPath.row]
            cell.textLabel?.text = mode.displayName
            cell.textLabel?.textColor = .label
            cell.accessoryType = (config.rowMode == mode) ? .checkmark : .none
            
            cell.imageView?.image = Self.rowIcon(mode == .fiveRows ? "rectangle.grid.1x2.fill" : "rectangle.grid.2x2.fill")
            cell.imageView?.tintColor = .secondaryLabel
            return cell

        case .height:
            let cell = tableView.dequeueReusableCell(withIdentifier: "slider", for: indexPath) as! SliderCell
            cell.configure(
                title: "Scale",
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

        case .keyCustomization:
            return altSchemeCell(for: indexPath, in: tableView)

        case .feedback:
            let cell = plainCell(for: indexPath)
            cell.textLabel?.textColor = .label
            switch indexPath.row {
            case 0:
                cell.textLabel?.text = "Haptic Feedback"
                cell.imageView?.image = Self.rowIcon("hand.tap.fill")
                cell.imageView?.tintColor = .secondaryLabel
                let sw = UISwitch()
                sw.isOn = config.hapticFeedbackEnabled
                sw.tag = 0
                sw.addTarget(self, action: #selector(toggleChanged(_:)), for: .valueChanged)
                cell.accessoryView = sw
            case 1:
                cell.textLabel?.text = "Sound Feedback"
                cell.imageView?.image = Self.rowIcon("speaker.wave.2.fill")
                cell.imageView?.tintColor = .secondaryLabel
                let sw = UISwitch()
                sw.isOn = config.soundFeedbackEnabled
                sw.tag = 1
                sw.addTarget(self, action: #selector(toggleChanged(_:)), for: .valueChanged)
                cell.accessoryView = sw
            case 2:
                cell.textLabel?.text = "Key Popups"
                cell.imageView?.image = Self.rowIcon("character.textbox")
                cell.imageView?.tintColor = .secondaryLabel
                let sw = UISwitch()
                sw.isOn = config.showKeyPopups
                sw.tag = 2
                sw.addTarget(self, action: #selector(toggleChanged(_:)), for: .valueChanged)
                cell.accessoryView = sw
            case 3:
                let sliderCell = tableView.dequeueReusableCell(withIdentifier: "slider", for: indexPath) as! SliderCell
                sliderCell.configure(
                    title: "Long Press",
                    value: Float(config.longPressDuration),
                    min: 0.15, max: 0.8,
                    valueString: String(format: "%.2fs", config.longPressDuration)
                )
                sliderCell.setEnabled(true)
                sliderCell.onValueChanged = { [weak self] val in
                    self?.config.longPressDuration = Double(val)
                    self?.saveConfig()
                    sliderCell.updateValueLabel(String(format: "%.2fs", val))
                }
                return sliderCell
            default: break
            }
            return cell

        case .macros:
            let cell = plainCell(for: indexPath)
            if indexPath.row < config.macros.count {
                let macro = config.macros[indexPath.row]
                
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
            } else {
                cell.textLabel?.attributedText = nil
                cell.textLabel?.text = "Add Macro"
                cell.textLabel?.textColor = .tintColor
                cell.imageView?.image = Self.rowIcon("plus.circle.fill")
                cell.imageView?.tintColor = nil // inherits the accent, dimming with it
                cell.accessoryType = .none
            }
            return cell
            
        case .data:
            let cell = plainCell(for: indexPath)
            let count = storedClipboardItemCount()
            cell.accessoryType = .none
            if count > 0 {
                cell.textLabel?.text = "Clear Clipboard History (\(count))"
                cell.textLabel?.textColor = .destructiveText
                cell.imageView?.tintColor = .destructiveText
                cell.selectionStyle = .default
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

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Alt Scheme Cells
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Builds a cell for one alt-character scheme.
    ///
    /// Two tap targets per row (standard iOS detail-button pattern):
    /// - Tap the row body  → selects this scheme as the active alt layout
    /// - Tap the ⓘ button → pushes to the per-key customizer
    private func altSchemeCell(for indexPath: IndexPath, in tableView: UITableView) -> UITableViewCell {
        // Use .subtitle style for two-line display (name + description).
        // Manual dequeue because UITableView.register always returns .default style.
        let reuseID = "schemeCell"
        let cell: UITableViewCell
        if let reused = tableView.dequeueReusableCell(withIdentifier: reuseID) {
            cell = reused
        } else {
            cell = UITableViewCell(style: .subtitle, reuseIdentifier: reuseID)
        }

        let schemes = AltScheme.allCases
        let scheme = schemes[indexPath.row]
        let isSelected = (config.altScheme == scheme)

        // ── Text ──────────────────────────────
        cell.textLabel?.text = displayName(for: scheme)
        cell.textLabel?.textColor = .label
        cell.textLabel?.font = .systemFont(ofSize: 17, weight: isSelected ? .semibold : .regular)

        cell.detailTextLabel?.text = subtitle(for: scheme)
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.detailTextLabel?.font = .systemFont(ofSize: 13, weight: .regular)

        // ── Selection indicator (leading image) ──
        let iconName = isSelected ? "checkmark.circle.fill" : "circle"
        cell.imageView?.image = Self.rowIcon(iconName, pointSize: 22)
        cell.imageView?.tintColor = isSelected ? nil : .systemGray3 // nil inherits the accent

        // ── Detail button (trailing ⓘ) ───────
        // Tapping this fires accessoryButtonTappedForRowWith → pushes to per-key customizer
        cell.accessoryType = .detailButton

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

    /// Display name for a layout ID (replaces the removed BaseLayouts.all dictionary).
    private func displayName(for id: LayoutID) -> String {
        switch id {
        case .standard: return "Standard"
        case .coding:   return "Coding"
        case .markdown: return "Markdown"
        case .symbols:  return "Symbols"
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Selection
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let section = Section(rawValue: indexPath.section) else { return }

        switch section {
        case .setup:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }

        case .layout:
            let layouts: [LayoutID] = LayoutID.allCases.filter { $0 != .symbols }
            config.activeLayoutID = layouts[indexPath.row]
            saveConfig()
            tableView.reloadSections(IndexSet(integer: section.rawValue), with: .none)

        case .rows:
            config.rowMode = RowMode.allCases[indexPath.row]
            saveConfig()
            tableView.reloadSections(IndexSet(integer: section.rawValue), with: .none)

        case .keyCustomization:
            // Tap the row body → select this alt-character scheme
            let schemes = AltScheme.allCases
            let selected = schemes[indexPath.row]
            guard config.altScheme != selected else { return }

            config.altScheme = selected
            saveConfig()
            tableView.reloadSections(IndexSet(integer: section.rawValue), with: .none)

        case .macros:
            if indexPath.row < config.macros.count {
                showEditMacro(at: indexPath.row)
            } else {
                showAddMacro()
            }
            
        case .data:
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

        default: break
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Detail Button (ⓘ) → Per-Key Customizer
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func tableView(_ tableView: UITableView, accessoryButtonTappedForRowWith indexPath: IndexPath) {
        guard Section(rawValue: indexPath.section) == .keyCustomization else { return }

        // Tapping ⓘ on a scheme row:
        // 1. Select the tapped scheme (so the customizer shows the right alts)
        // 2. Push to the per-key customizer
        let schemes = AltScheme.allCases
        let tapped = schemes[indexPath.row]
        if config.altScheme != tapped {
            config.altScheme = tapped
            saveConfig()
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)
        }

        let vc = KeyCustomizationViewController()
        vc.config = config
        vc.layoutID = config.activeLayoutID
        vc.delegate = self
        navigationController?.pushViewController(vc, animated: true)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Editing Support
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        guard let section = Section(rawValue: indexPath.section) else { return false }
        return section == .macros && indexPath.row < config.macros.count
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
        switch sender.tag {
        case 0: config.hapticFeedbackEnabled = sender.isOn
        case 1: config.soundFeedbackEnabled = sender.isOn
        case 2: config.showKeyPopups = sender.isOn
        case 3:
            config.splitsOnWideScreens = sender.isOn
            // The gap slider only applies while splitting is on.
            tableView.reloadRows(at: [IndexPath(row: 1, section: Section.wideScreen.rawValue)], with: .none)
        default: break
        }
        saveConfig()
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
        // Reload the key customization section to update the footer count
        tableView.reloadSections(IndexSet(integer: Section.keyCustomization.rawValue), with: .none)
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
