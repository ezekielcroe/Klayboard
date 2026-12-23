// KeyboardDataStructures.swift
// Power-User iOS Keyboard — Core Data Layer
//
// All layout data is hardcoded as Swift structs (no JSON parsing at init).
// UserOverride and MacroDefinition are serialized via Codable to App Group UserDefaults.

import Foundation
import CoreGraphics

// MARK: - App Group Constants

enum AppConstants {
    static let appGroupID      = "group.com.GeekyZeke.Klayboard"
    static let userConfigKey   = "userConfiguration"
    /// The saved settings as they were before a load had to skip or
    /// default part of them. Kept so the data isn't lost when the app next
    /// saves; written once and never overwritten.
    static let unreadableConfigBackupKey = "userConfiguration.unreadableBackup"
    static let clipboardHistoryKey = "clipboardHistory"
}

// ─────────────────────────────────────────────
// MARK: - Key Action Model
// ─────────────────────────────────────────────

/// Every possible action a key can perform.
/// Kept as a flat enum so the touch handler is a single switch — no polymorphism overhead.
enum KeyAction: Codable, Hashable {
    // Basic input
    case character(String)
    case space
    case returnKey
    case backspace

    // Modifiers / state
    case shift
    case capsLock
    case switchLayout(LayoutID)

    // Cursor navigation
    case moveCursorForwardWord
    case moveCursorBackwardWord
    case moveCursorForward
    case moveCursorBackward

    // Deletion
    case deleteWord
    case deleteToLineStart
    /// Deletes the character after the cursor.
    case forwardDelete

    // Text manipulation
    case toggleCase
    case insertMacro(String)
    case shiftTab

    // Clipboard
    case copy
    case copyAndSave        // copy + add to Klayboard's clipboard history
    case paste
    case showClipboardHistory
    case showEmojiPicker

    // Row visibility
    case toggleUtilityRow

    // Utility
    case dismissKeyboard
    case nextKeyboard
    case none
}

// ─────────────────────────────────────────────
// MARK: - Key Definition
// ─────────────────────────────────────────────

/// A single key on the keyboard.
/// `widthMultiplier` is relative to a 1.0-unit standard character key.
struct KeyDefinition: Codable, Hashable {
    let id: String
    let label: String
    let action: KeyAction
    let altAction: KeyAction?       // long-press / swipe-down secondary
    let swipeUpAction: KeyAction? // swipe-up tertiary
    let widthMultiplier: CGFloat
    let style: KeyStyle

    init(
        id: String,
        label: String,
        action: KeyAction,
        altAction: KeyAction? = nil,
        swipeUpAction: KeyAction? = nil,
        widthMultiplier: CGFloat = 1.0,
        style: KeyStyle = .standard
    ) {
        self.id = id
        self.label = label
        self.action = action
        self.altAction = altAction
        self.swipeUpAction = swipeUpAction
        self.widthMultiplier = widthMultiplier
        self.style = style
    }
}

extension KeyDefinition {
    /// The letter a swipe up on this key types in the other case, or nil.
    /// Only plain letter keys qualify, and an explicit `swipeUpAction`
    /// (the spacebar's dismiss, for instance) always takes precedence.
    var caseSwipeLetter: String? {
        guard swipeUpAction == nil,
              style == .standard,
              case .character(let c) = action,
              c.count == 1,
              c.uppercased() != c.lowercased() else { return nil }
        return c
    }

    /// The text a swipe on this key types, or nil when the swipe does
    /// something else (such as moving the cursor) or nothing.
    func textTyped(bySwipingUp up: Bool, shiftState: ShiftState) -> String? {
        if up, let letter = caseSwipeLetter { return shiftState.swipeUp(letter).text }
        guard case .character(let c) = up ? swipeUpAction : altAction else { return nil }
        return shiftState.tap(c).text
    }
}

extension KeyDefinition {
    /// What VoiceOver reads for this key. Icon keys (`sf:` labels) are
    /// named by their action; character keys read their character.
    var accessibilityName: String {
        switch action {
        case .character(let c):
            switch c {
            case " ":  return "space"
            case "\t": return "tab"
            default:   return c
            }
        case .space:                  return "space"
        case .returnKey:              return "return"
        case .backspace:              return "delete"
        case .shift:                  return "shift"
        case .capsLock:               return "caps lock"
        case .switchLayout(let id):
            switch id {
            case .symbols:  return "symbols"
            case .standard: return label.hasPrefix("sf:") ? "standard layout" : label
            case .coding:   return "coding layout"
            case .markdown: return "markdown layout"
            case .numpad:   return "number pad"
            }
        case .moveCursorForwardWord:  return "next word"
        case .moveCursorBackwardWord: return "previous word"
        case .moveCursorForward:      return "move cursor right"
        case .moveCursorBackward:     return "move cursor left"
        case .deleteWord:             return "delete word"
        case .deleteToLineStart:      return "delete to line start and copy"
        case .forwardDelete:          return "delete forward"
        case .toggleCase:             return "change case"
        case .insertMacro:            return label.hasPrefix("sf:") ? "insert snippet" : label
        case .shiftTab:               return "shift tab"
        case .copy:                   return "copy"
        case .copyAndSave:            return "copy and save"
        case .paste:                  return "paste"
        case .showClipboardHistory:   return "clipboard history"
        case .showEmojiPicker:        return "emoji"
        case .toggleUtilityRow:       return "show or hide tools row"
        case .dismissKeyboard:        return "hide keyboard"
        case .nextKeyboard:           return "next keyboard"
        case .none:                   return label.hasPrefix("sf:") ? "" : label
        }
    }
}

// ─────────────────────────────────────────────
// MARK: - Shift State
// ─────────────────────────────────────────────

enum ShiftState: Equatable {
    case off
    case shifted
    case capsLock

    /// What a tap on a character key inserts, and the shift state after it.
    /// A one-shot shift is used up; caps lock stays.
    func tap(_ character: String) -> (text: String, next: ShiftState) {
        switch self {
        case .off:      return (character, .off)
        case .shifted:  return (character.uppercased(), .off)
        case .capsLock: return (character.uppercased(), .capsLock)
        }
    }

    /// What a swipe up on a letter inserts: a capital, or a lowercase letter
    /// while caps lock is on. A one-shot shift is used up, as a tap would.
    func swipeUp(_ letter: String) -> (text: String, next: ShiftState) {
        switch self {
        case .off:      return (letter.uppercased(), .off)
        case .shifted:  return (letter.uppercased(), .off)
        case .capsLock: return (letter.lowercased(), .capsLock)
        }
    }
}

enum KeyStyle: String, Codable, Hashable {
    case standard
    case modifier
    case utility
    case spacebar
    /// The number pad's arithmetic keys: they type characters like
    /// `.standard`, but are shaded so the digits stand out as a block.
    case operation
    /// A return key showing a field's action (Send, Search…).
    case action

    /// Keys that type a character, and so take part in touch targeting,
    /// swipe-up capitals and the accent picker.
    var typesCharacters: Bool { self == .standard || self == .operation }
}

// ─────────────────────────────────────────────
// MARK: - Layout Row
// ─────────────────────────────────────────────

struct LayoutRow: Codable, Hashable {
    let keys: [KeyDefinition]
    let baseHeight: CGFloat         // default height in points before user scaling
    let tag: RowTag                 // semantic tag for conditional visibility

    init(keys: [KeyDefinition], baseHeight: CGFloat = 44.0, tag: RowTag = .alpha) {
        self.keys = keys
        self.baseHeight = baseHeight
        self.tag = tag
    }
}

/// Semantic row tags control which rows are visible in 5-row vs 6-row mode.
enum RowTag: String, Codable, Hashable {
    case utility        // Row 1 — hideable in 5-row mode
    case number         // Row 2 — always visible
    case alpha          // Rows 3-5 — always visible
    case bottom         // Spacebar row — always visible
}

// ─────────────────────────────────────────────
// MARK: - Layout Identifier
// ─────────────────────────────────────────────

/// Which alt-character mapping appears on swipe-down / long-press.
enum AltScheme: String, Codable, CaseIterable {
    case familiar   // US keyboard-inspired, writing-friendly
    case grouped    // Characters grouped by function in spatial clusters
}

enum LayoutID: String, Codable, Hashable, CaseIterable {
    case standard
    case coding
    case markdown
    case symbols
    /// Digits and arithmetic, opened by number fields.
    case numpad

    /// The layouts Settings offers as the default. Symbols and the number
    /// pad are reached from the keyboard, never chosen as a default.
    static let defaultChoices: [LayoutID] = [.standard, .coding, .markdown]
}

// ─────────────────────────────────────────────
// MARK: - Keyboard Theme
// ─────────────────────────────────────────────

/// Light or dark keys. Automatic follows the system, and also goes dark
/// when the text field asks for a dark keyboard, as the iOS keyboard does.
enum KeyboardTheme: String, Codable, CaseIterable {
    case automatic
    case light
    case dark

    var displayName: String {
        switch self {
        case .automatic: return "Automatic"
        case .light:     return "Light"
        case .dark:      return "Dark"
        }
    }
}

// ─────────────────────────────────────────────
// MARK: - Row Mode
// ─────────────────────────────────────────────

/// User preference for keyboard row count.
enum RowMode: String, Codable, Hashable, CaseIterable {
    case fiveRows           // utility row hidden; toggle button in bottom row
    case sixRows            // all rows visible

    var displayName: String {
        switch self {
        case .fiveRows: return "5 Rows (Compact)"
        case .sixRows:  return "6 Rows (Full)"
        }
    }
}

// ─────────────────────────────────────────────
// MARK: - Full Keyboard Layout
// ─────────────────────────────────────────────

struct KeyboardLayout: Codable, Hashable {
    let id: LayoutID
    let displayName: String
    let rows: [LayoutRow]

    /// Returns visible rows based on row mode and utility-row toggle state.
    func visibleRows(mode: RowMode, utilityExpanded: Bool) -> [LayoutRow] {
        switch mode {
        case .sixRows:
            return rows
        case .fiveRows:
            if utilityExpanded {
                return rows  // temporarily show all when toggled
            }
            return rows.filter { $0.tag != .utility }
        }
    }

    /// Total height for the given configuration.
    func totalHeight(mode: RowMode, utilityExpanded: Bool, scale: CGFloat, spacing: CGFloat = 6.0) -> CGFloat {
        let visible = visibleRows(mode: mode, utilityExpanded: utilityExpanded)
        let rowHeights = visible.reduce(0) { $0 + ($1.baseHeight * scale) }
        return rowHeights + spacing * CGFloat(max(visible.count - 1, 0))
    }

    /// Returns a copy with the specified key ID removed from all rows.
    /// Used to strip the globe key when `needsInputModeSwitchKey` is false.
    func removingKey(withID keyID: String) -> KeyboardLayout {
        let filteredRows = rows.map { row in
            let filtered = row.keys.filter { $0.id != keyID }
            return LayoutRow(keys: filtered, baseHeight: row.baseHeight, tag: row.tag)
        }
        return KeyboardLayout(id: id, displayName: displayName, rows: filteredRows)
    }
}

// ─────────────────────────────────────────────
// MARK: - Macro Definition
// ─────────────────────────────────────────────

struct MacroDefinition: Codable, Hashable, Identifiable {
    let id: UUID
    let trigger: String
    let expansion: String
    let isEnabled: Bool

    init(trigger: String, expansion: String, isEnabled: Bool = true) {
        self.id = UUID()
        self.trigger = trigger
        self.expansion = expansion
        self.isEnabled = isEnabled
    }
}

extension MacroDefinition {
    /// Keeps the identity of an edited macro, and its on/off state unless
    /// a new one is given.
    func replacing(trigger: String, expansion: String, isEnabled: Bool? = nil) -> MacroDefinition {
        MacroDefinition(id: id, trigger: trigger, expansion: expansion,
                        isEnabled: isEnabled ?? self.isEnabled)
    }

    private init(id: UUID, trigger: String, expansion: String, isEnabled: Bool) {
        self.id = id
        self.trigger = trigger
        self.expansion = expansion
        self.isEnabled = isEnabled
    }
}

/// Field checks for the macro editor. Messages say what to do next.
enum MacroValidation {
    static func triggerError(_ trigger: String, existing: [MacroDefinition], editing id: UUID?) -> String? {
        if trigger.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Add a trigger, such as @@."
        }
        if existing.contains(where: { $0.trigger == trigger && $0.id != id }) {
            return "Another macro already uses \u{201C}\(trigger)\u{201D}. Pick a different trigger."
        }
        return nil
    }

    static func expansionError(_ expansion: String) -> String? {
        expansion.isEmpty ? "Add the text this trigger should insert." : nil
    }
}

// ─────────────────────────────────────────────
// MARK: - User Override
// ─────────────────────────────────────────────

struct UserOverride: Codable, Hashable, Identifiable {
    let id: UUID
    let targetKeyID: String
    let newLabel: String?
    let newAction: KeyAction
    let newAltAction: KeyAction?
    let appliesToLayouts: Set<LayoutID>

    init(
        targetKeyID: String,
        newLabel: String? = nil,
        newAction: KeyAction,
        newAltAction: KeyAction? = nil,
        appliesToLayouts: Set<LayoutID> = []
    ) {
        self.id = UUID()
        self.targetKeyID = targetKeyID
        self.newLabel = newLabel
        self.newAction = newAction
        self.newAltAction = newAltAction
        self.appliesToLayouts = appliesToLayouts
    }

    /// An empty `appliesToLayouts` means every layout.
    func applies(to layout: LayoutID) -> Bool {
        appliesToLayouts.isEmpty || appliesToLayouts.contains(layout)
    }

    func targets(_ keyID: String, in layout: LayoutID) -> Bool {
        targetKeyID == keyID && applies(to: layout)
    }
}

// ─────────────────────────────────────────────
// MARK: - Height Configuration
// ─────────────────────────────────────────────

struct HeightConfiguration: Codable, Hashable {
    /// Scale factor applied to every row's baseHeight. Range: 0.75 … 1.4
    var scaleFactor: CGFloat

    static let `default` = HeightConfiguration(scaleFactor: 1.0)
    static let compact   = HeightConfiguration(scaleFactor: 0.80)
    static let tall      = HeightConfiguration(scaleFactor: 1.25)

    var clamped: CGFloat { min(max(scaleFactor, 0.75), 1.4) }
}

// ─────────────────────────────────────────────
// MARK: - Aggregate User Configuration
// ─────────────────────────────────────────────

struct UserConfiguration: Codable {
    var activeLayoutID: LayoutID
    var altScheme: AltScheme
    var rowMode: RowMode
    var macros: [MacroDefinition]
    var overrides: [UserOverride]
    var height: HeightConfiguration
    var hapticFeedbackEnabled: Bool
    var soundFeedbackEnabled: Bool
    var showKeyPopups: Bool
    var longPressDuration: Double
    /// Optional so configurations saved before this setting existed still
    /// decode (synthesized Codable treats a missing optional key as nil).
    /// Read through `splitsOnWideScreens`.
    var wideScreenSplit: Bool? = nil

    /// Split the keys into two thumb-sized halves when the keyboard is wide
    /// (e.g. the unfolded iPhone Duo). On by default.
    var splitsOnWideScreens: Bool {
        get { wideScreenSplit ?? true }
        set { wideScreenSplit = newValue }
    }

    /// Optional for the same reason as `wideScreenSplit`.
    /// Read through `splitGap`.
    var splitGapFraction: Double? = nil

    /// Share of the keyboard's width left empty between the two halves of
    /// a split keyboard. Smaller = halves closer together, keys wider.
    var splitGap: Double {
        get { Self.clampedSplitGap(splitGapFraction ?? Self.defaultSplitGap) }
        set { splitGapFraction = Self.clampedSplitGap(newValue) }
    }

    // ── Typing rules ─────────────────────────
    // Optional for the same reason as `wideScreenSplit`; read through the
    // properties below. All default to on, the behaviour before they existed.

    var doubleSpacePeriod: Bool? = nil
    var shiftAfterDoubleSpacePeriod: Bool? = nil

    /// Two quick spaces after a word type ". ".
    var typesPeriodOnDoubleSpace: Bool {
        get { doubleSpacePeriod ?? true }
        set { doubleSpacePeriod = newValue }
    }

    /// Shift turns on after the double-space period.
    var shiftsAfterPeriod: Bool {
        get { shiftAfterDoubleSpacePeriod ?? true }
        set { shiftAfterDoubleSpacePeriod = newValue }
    }

    // ── Text fields ──────────────────────────

    var fieldNumberPad: Bool? = nil
    var fieldReturnLabel: Bool? = nil

    /// Number, decimal, phone and one-time-code fields open the number pad.
    var opensNumberPadInNumberFields: Bool {
        get { fieldNumberPad ?? true }
        set { fieldNumberPad = newValue }
    }

    /// The return key shows the field's label (Send, Search, Go…).
    var returnKeyFollowsField: Bool {
        get { fieldReturnLabel ?? true }
        set { fieldReturnLabel = newValue }
    }

    // ── Appearance ───────────────────────────

    var themeChoice: KeyboardTheme? = nil

    var theme: KeyboardTheme {
        get { themeChoice ?? .automatic }
        set { themeChoice = newValue }
    }

    var swipeHints: Bool? = nil

    /// The small swipe-down symbols in the keys' corners. Swiping works
    /// the same with them hidden.
    var showsSwipeHints: Bool {
        get { swipeHints ?? true }
        set { swipeHints = newValue }
    }

    static let defaultSplitGap: Double = 0.44
    static let splitGapRange: ClosedRange<Double> = 0.15...0.60

    private static func clampedSplitGap(_ value: Double) -> Double {
        min(max(value, splitGapRange.lowerBound), splitGapRange.upperBound)
    }

    static let `default` = UserConfiguration(
        activeLayoutID: .standard,
        altScheme: .familiar,
        rowMode: .sixRows,
        macros: [],
        overrides: [],
        height: .default,
        hapticFeedbackEnabled: true,
        soundFeedbackEnabled: false,
        showKeyPopups: true,
        longPressDuration: 0.2
    )
}

// ─────────────────────────────────────────────
// MARK: - App Group Persistence
// ─────────────────────────────────────────────

extension UserConfiguration {
    func save() {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return }
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: AppConstants.userConfigKey)
            defaults.synchronize()
        }
    }

    /// Loads forgivingly: a setting that can't be read falls back to its
    /// default and an unreadable macro or override is skipped, so one bad
    /// value can't reset everything. Whenever anything was skipped or the
    /// data couldn't be read at all, the original is backed up first.
    static func load() -> UserConfiguration {
        guard
            let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
            let data = defaults.data(forKey: AppConstants.userConfigKey)
        else {
            return .default
        }
        let report = DecodeReport()
        let decoder = JSONDecoder()
        decoder.userInfo[DecodeReport.key] = report
        let config = try? decoder.decode(UserConfiguration.self, from: data)
        if config == nil || report.lostSomething,
           defaults.data(forKey: AppConstants.unreadableConfigBackupKey) == nil {
            defaults.set(data, forKey: AppConstants.unreadableConfigBackupKey)
        }
        return config ?? .default
    }
}

/// Collects whether a forgiving decode had to drop anything.
final class DecodeReport {
    static let key = CodingUserInfoKey(rawValue: "klayboard.decodeReport")!
    var lostSomething = false
}

extension UserConfiguration {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let report = decoder.userInfo[DecodeReport.key] as? DecodeReport
        let base = UserConfiguration.default

        /// A present key that can't be read is a loss; a missing key
        /// (a setting added by a later version) is not.
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            guard c.contains(key) else { return fallback }
            if let v = try? c.decode(T.self, forKey: key) { return v }
            report?.lostSomething = true
            return fallback
        }
        func items<T: Decodable>(_ key: CodingKeys) -> [T] {
            guard c.contains(key) else { return [] }
            guard let wrapped = try? c.decode([Lossy<T>].self, forKey: key) else {
                report?.lostSomething = true
                return []
            }
            if wrapped.contains(where: { $0.value == nil }) { report?.lostSomething = true }
            return wrapped.compactMap(\.value)
        }

        self.init(
            activeLayoutID: value(.activeLayoutID, base.activeLayoutID),
            altScheme: value(.altScheme, base.altScheme),
            rowMode: value(.rowMode, base.rowMode),
            macros: items(.macros),
            overrides: items(.overrides),
            height: value(.height, base.height),
            hapticFeedbackEnabled: value(.hapticFeedbackEnabled, base.hapticFeedbackEnabled),
            soundFeedbackEnabled: value(.soundFeedbackEnabled, base.soundFeedbackEnabled),
            showKeyPopups: value(.showKeyPopups, base.showKeyPopups),
            longPressDuration: value(.longPressDuration, base.longPressDuration),
            wideScreenSplit: value(.wideScreenSplit, base.wideScreenSplit),
            splitGapFraction: value(.splitGapFraction, base.splitGapFraction),
            doubleSpacePeriod: value(.doubleSpacePeriod, base.doubleSpacePeriod),
            shiftAfterDoubleSpacePeriod: value(.shiftAfterDoubleSpacePeriod, base.shiftAfterDoubleSpacePeriod),
            fieldNumberPad: value(.fieldNumberPad, base.fieldNumberPad),
            fieldReturnLabel: value(.fieldReturnLabel, base.fieldReturnLabel),
            themeChoice: value(.themeChoice, base.themeChoice),
            swipeHints: value(.swipeHints, base.swipeHints)
        )
    }
}

/// One array element that decodes to nil instead of failing the array.
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

// ─────────────────────────────────────────────
// MARK: - Override Application
// ─────────────────────────────────────────────

extension KeyboardLayout {
    func applying(overrides: [UserOverride]) -> KeyboardLayout {
        let applicable = overrides.filter { $0.applies(to: id) }
        guard !applicable.isEmpty else { return self }

        let map = Dictionary(applicable.map { ($0.targetKeyID, $0) },
                             uniquingKeysWith: { _, latest in latest })

        let patchedRows = rows.map { row in
            LayoutRow(
                keys: row.keys.map { key in
                    guard let ov = map[key.id] else { return key }
                    return KeyDefinition(
                        id: key.id,
                        label: ov.newLabel ?? key.label,
                        action: ov.newAction,
                        altAction: ov.newAltAction ?? key.altAction,
                        swipeUpAction: key.swipeUpAction,
                        widthMultiplier: key.widthMultiplier,
                        // A return key remapped to type something else no
                        // longer performs the field's action.
                        style: key.style == .action && ov.newAction != key.action ? .modifier : key.style
                    )
                },
                baseHeight: row.baseHeight,
                tag: row.tag
            )
        }
        return KeyboardLayout(id: id, displayName: displayName, rows: patchedRows)
    }
}
