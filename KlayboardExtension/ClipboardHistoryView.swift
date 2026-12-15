// ClipboardHistoryView.swift
// Overlay panel that displays clipboard history within the keyboard bounds.
//
// Shows a scrollable list of recent clipboard items. Tap an item to paste it.
// Rendered as an overlay on top of the keyboard rows.

import UIKit

protocol ClipboardHistoryViewDelegate: AnyObject {
    func clipboardHistoryDidSelect(text: String)
    func clipboardHistoryDidDismiss()
    func clipboardHistoryDidClear()
    func clipboardHistoryDidRemove(text: String)
}

final class ClipboardHistoryView: UIView {

    weak var delegate: ClipboardHistoryViewDelegate?

    private var items: [String] = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerView = UIView()
    private let emptyLabel = UILabel()
    private let clearButton = UIButton(type: .system)
    private let cellID = "ClipboardCell"
    private var confirmView: UIView?
    /// Without Full Access the keyboard can't read or save the clipboard,
    /// so the empty state explains that instead.
    private let hasFullAccess: Bool

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Init
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    init(items: [String], hasFullAccess: Bool) {
        self.items = items
        self.hasFullAccess = hasFullAccess
        super.init(frame: .zero)
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Setup
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func setupUI() {
        // Opaque: the keys must not show through the list.
        backgroundColor = UIColor.systemBackground
        layer.cornerRadius = 10
        layer.masksToBounds = true

        // ── Header bar ────────────────────────
        headerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.backgroundColor = UIColor.secondarySystemBackground
        addSubview(headerView)

        let titleLabel = UILabel()
        titleLabel.text = "Clipboard History"
        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(titleLabel)

        let closeButton = UIButton(type: .system)
        closeButton.setImage(
            UIImage(systemName: "xmark.circle.fill",
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .medium)),
            for: .normal
        )
        closeButton.tintColor = .secondaryLabel
        closeButton.accessibilityLabel = "Close clipboard history"
        closeButton.addTarget(self, action: #selector(didTapClose), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(closeButton)

        clearButton.setTitle("Clear", for: .normal)
        clearButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        clearButton.setTitleColor(.destructiveText, for: .normal)
        clearButton.addTarget(self, action: #selector(didTapClear), for: .touchUpInside)
        clearButton.translatesAutoresizingMaskIntoConstraints = false
        clearButton.isHidden = items.isEmpty
        headerView.addSubview(clearButton)

        // ── Table view ────────────────────────
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellID)
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        tableView.backgroundColor = .clear
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 52
        addSubview(tableView)

        // ── Empty state ───────────────────────
        emptyLabel.text = hasFullAccess
            ? "No clipboard history yet.\nCopy some text and it will appear here."
            : "Clipboard history needs Full Access.\nTurn it on in Settings → General → Keyboard → Keyboards → Klayboard."
        emptyLabel.font = UIFont.systemFont(ofSize: 14, weight: .regular)
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = !items.isEmpty
        addSubview(emptyLabel)

        // ── Constraints ───────────────────────
        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: topAnchor),
            headerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 44),

            titleLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 14),

            clearButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            clearButton.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -4),
            clearButton.heightAnchor.constraint(equalToConstant: 44),
            clearButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),

            closeButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -2),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),

            tableView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 10),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 30),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -30),
        ])
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Actions
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    @objc private func didTapClose() {
        delegate?.clipboardHistoryDidDismiss()
    }

    /// Clearing deletes every saved item, so it asks first, inside the
    /// panel (a keyboard can't present an alert). Cancel is the default.
    @objc private func didTapClear() {
        guard confirmView == nil, !items.isEmpty else { return }
        let n = items.count

        let panel = UIView()
        panel.backgroundColor = .systemBackground
        panel.translatesAutoresizingMaskIntoConstraints = false

        let title = UILabel()
        title.text = "Delete all \(n) clipboard item\(n == 1 ? "" : "s")?"
        title.font = .systemFont(ofSize: 16, weight: .semibold)
        title.textAlignment = .center
        title.numberOfLines = 0

        let body = UILabel()
        body.text = "Klayboard's saved history is erased. Your current clipboard stays. This can't be undone."
        body.font = .systemFont(ofSize: 14)
        body.textColor = .secondaryLabel
        body.textAlignment = .center
        body.numberOfLines = 0

        var cancelConfig = UIButton.Configuration.gray()
        cancelConfig.title = "Cancel"
        let cancel = UIButton(configuration: cancelConfig)
        cancel.addTarget(self, action: #selector(cancelClear), for: .touchUpInside)

        var deleteConfig = UIButton.Configuration.filled()
        deleteConfig.title = "Delete History"
        deleteConfig.baseBackgroundColor = .destructiveText
        let delete = UIButton(configuration: deleteConfig)
        delete.addTarget(self, action: #selector(confirmClear), for: .touchUpInside)

        let buttons = UIStackView(arrangedSubviews: [cancel, delete])
        buttons.spacing = 12
        buttons.distribution = .fillEqually
        [cancel, delete].forEach { $0.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true }

        let stack = UIStackView(arrangedSubviews: [title, body, buttons])
        stack.axis = .vertical
        stack.spacing = 8
        stack.setCustomSpacing(16, after: body)
        stack.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(stack)
        addSubview(panel)

        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.centerYAnchor.constraint(equalTo: panel.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -24),
        ])
        confirmView = panel
        clearButton.isEnabled = false
        UIAccessibility.post(notification: .screenChanged, argument: cancel)
    }

    @objc private func cancelClear() {
        dismissConfirm()
        UIAccessibility.post(notification: .screenChanged, argument: clearButton)
    }

    @objc private func confirmClear() {
        dismissConfirm()
        delegate?.clipboardHistoryDidClear()
        UIAccessibility.post(notification: .announcement, argument: "Clipboard history deleted")
    }

    private func dismissConfirm() {
        confirmView?.removeFromSuperview()
        confirmView = nil
        clearButton.isEnabled = true
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Update
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func updateItems(_ newItems: [String]) {
        items = newItems
        emptyLabel.isHidden = !items.isEmpty
        clearButton.isHidden = items.isEmpty
        tableView.reloadData()
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - UITableViewDataSource / Delegate
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

extension ClipboardHistoryView: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellID, for: indexPath)
        let text = items[indexPath.row]

        // Build a preview that shows both the start and end of long items,
        // so the user can identify which clipboard entry is which.
        let flat = text.replacingOccurrences(of: "\n", with: " ↵ ")
        let displayText: String
        if flat.count > 80 {
            let head = String(flat.prefix(40))
            let tail = String(flat.suffix(25))
            displayText = "\(head) … \(tail)  (\(text.count) chars)"
        } else {
            displayText = flat
        }

        cell.textLabel?.text = displayText
        cell.textLabel?.font = UIFont.systemFont(ofSize: 14, weight: .regular)
        cell.textLabel?.textColor = .label
        cell.textLabel?.numberOfLines = 3
        cell.backgroundColor = .clear
        cell.selectionStyle = .default

        // Badge the most recent item
        if indexPath.row == 0 {
            cell.textLabel?.font = UIFont.systemFont(ofSize: 14, weight: .medium)
            let attachment = NSTextAttachment()
            let config = UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)
            attachment.image = UIImage(systemName: "doc.on.clipboard.fill", withConfiguration: config)?
                .withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
            let icon = NSMutableAttributedString(attachment: attachment)
            icon.append(NSAttributedString(string: "  " + displayText))
            cell.textLabel?.attributedText = icon
        }

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let text = items[indexPath.row]
        delegate?.clipboardHistoryDidSelect(text: text)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        // Capture the ITEM, not the index path. The handler runs when the
        // user taps "Remove", by which time the list may have changed (e.g.
        // Clear was tapped, or another row was removed) and the captured
        // row would be stale or out of range → crash. Items are unique, so
        // the text identifies the row.
        guard indexPath.row < items.count else { return nil }
        let text = items[indexPath.row]

        let delete = UIContextualAction(style: .destructive, title: "Remove") { [weak self] _, _, completion in
            guard let self = self, let row = self.items.firstIndex(of: text) else {
                completion(false)
                return
            }
            self.items.remove(at: row)
            tableView.deleteRows(at: [IndexPath(row: row, section: indexPath.section)], with: .automatic)
            self.emptyLabel.isHidden = !self.items.isEmpty
            self.clearButton.isHidden = self.items.isEmpty
            // Persist — previously only the on-screen copy was edited, so the
            // item reappeared the next time the panel opened.
            self.delegate?.clipboardHistoryDidRemove(text: text)
            completion(true)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }
}
