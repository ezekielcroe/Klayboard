// KeyboardViewController.swift
// The UIInputViewController — entry point for the keyboard extension.
//
// PERFORMANCE: Shift-state changes call updateKeyboardView() which does NOT
// rebuild key views — it only updates labels in-place. Full rebuilds only
// happen on layout switch, row-mode toggle, or config reload.

import UIKit
import AudioToolbox

final class KeyboardViewController: UIInputViewController {

    // ── State ──────────────────────────────────
    private var config: UserConfiguration = .default
    private var currentLayout: KeyboardLayout!
    private var shiftState: ShiftState = .off
    private var utilityRowExpanded: Bool = false
    /// The letters layout (standard, coding or markdown) that ABC returns
    /// to from Symbols or the number pad.
    private var lettersLayoutID: LayoutID = .standard
    private var lastSpaceTapTime: CFTimeInterval = 0

    // ── Text field ─────────────────────────────
    /// What the focused field asks for (number pad, return label, dark).
    private var fieldTraits: FieldTraits = .plain

    // ── Trackpad lines ─────────────────────────
    /// Set while the space bar trackpad is active.
    private var lineNavigator: LineNavigator?
    /// Set while waiting for the field to report a line moved down into.
    private var unseenLineStep: UnseenLineStep?
    /// Line moves asked for during that wait, made once it ends.
    private var queuedLineMoves = 0
    private static let unseenLinePollInterval: TimeInterval = 0.025
    private static let unseenLinePollLimit = 6

    // ── Caps lock ──────────────────────────────
    /// Shift → caps lock only if the second tap lands within this window.
    /// A slower second tap means "cancel shift", not "lock".
    private static let capsLockDoubleTapWindow: CFTimeInterval = 0.35
    private var lastShiftTapTime: CFTimeInterval = 0

    // ── Bigram context ─────────────────────────
    /// The last few characters before the cursor, maintained locally from
    /// our own insertions. The document proxy's context lags our inserts
    /// during fast typing, so it is only read (re-synced) after edits we
    /// can't track character-by-character.
    private var contextBuffer: String = ""
    private var contextNeedsResync = true
    private static let contextBufferLength = 4
    /// Whether `contextBuffer` holds everything before the cursor, so a
    /// word that fills it is known to start at the field start.
    private var contextReachesFieldStart = false
    /// The word-end prior needs up to three letters of the current word;
    /// a shorter buffer that doesn't reach the field start is re-synced.
    private static let minimumContextLength = 3

    // ── Engines ────────────────────────────────
    private let macroEngine = MacroEngine()
    private let cursorEngine = CursorEngine()
    private let clipboardHistory = ClipboardHistory()
    private var clipboardHistoryView: ClipboardHistoryView?
    private var haptic: UIImpactFeedbackGenerator?
    private var emojiPickerView: EmojiPickerView?

    // ── Rendering ──────────────────────────────
    private var keyboardView: KeyboardRenderView!
    private var heightConstraint: NSLayoutConstraint?
    private var containerHeightConstraint: NSLayoutConstraint?

    // ── Delete repeat ──────────────────────────
    private var deleteTimer: Timer?
    private var deleteRepeatCount: Int = 0
    private var deleteRepeatHasFired: Bool = false

    // ── Toast overlay ────────────────────────
    private var toastLabel: UILabel?

    // ── Sound ─────────────────────────────────
    private static let clickSoundID: SystemSoundID    = 1104
    private static let deleteSoundID: SystemSoundID   = 1155
    private static let modifierSoundID: SystemSoundID = 1156

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Lifecycle
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    override func viewDidLoad() {
        super.viewDidLoad()
        loadConfiguration()
        buildKeyboardView()

        let defaults = UserDefaults(suiteName: AppConstants.appGroupID)
        defaults?.set(Date().timeIntervalSince1970, forKey: "keyboardExtensionActivated")
        defaults?.synchronize()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadConfiguration()
        updateForField(appearing: true)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateHeight()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        keyboardView?.setNeedsLayout()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        // keyboardView is sized by constraints (pinned to the edges, fixed
        // height); let them resolve the new width instead of assigning a
        // frame, which briefly made the key area as tall as the whole view.
        coordinator.animate(alongsideTransition: { _ in
            self.updateHeight()
            self.view.setNeedsLayout()
            self.view.layoutIfNeeded()
        })
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Next appearance may be a different field.
        invalidateTextContext()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        checkContextConsistency()
        updateForField()
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        checkContextConsistency()
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        haptic = nil
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Configuration
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func loadConfiguration() {
        config = UserConfiguration.load()
        lettersLayoutID = config.activeLayoutID
        macroEngine.loadMacros(builtIn: BuiltInMacros.expansions, user: config.macros)

        if config.hapticFeedbackEnabled {
            haptic = UIImpactFeedbackGenerator(style: .light)
            haptic?.prepare()
        } else {
            haptic = nil
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - View Construction
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func buildKeyboardView() {
        keyboardView = KeyboardRenderView()

        keyboardView.translatesAutoresizingMaskIntoConstraints = false

        keyboardView.actionHandler = { [weak self] action in
            self?.handleAction(action)
        }
        keyboardView.longPressActionHandler = { [weak self] action in
            self?.handleAction(action)
        }
        keyboardView.caseSwipeHandler = { [weak self] letter in
            self?.handleCaseSwipe(letter)
        }
        keyboardView.deleteBeganHandler = { [weak self] in
            self?.startDeleteRepeat()
        }
        keyboardView.deleteEndedHandler = { [weak self] in
            self?.stopDeleteRepeat()
        }
        
        keyboardView.cursorModeBeganHandler = { [weak self] in
            guard let self else { return }
            self.playHaptic()
            self.lineNavigator = self.makeLineNavigator()
        }
        keyboardView.cursorModeMovedHandler = { [weak self] offset in
            self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
            self?.lineNavigator?.movedSideways(by: offset)
        }
        keyboardView.cursorModeLineHandler = { [weak self] lines in
            self?.moveCursor(byLines: lines)
        }
        keyboardView.cursorModeEndedHandler = { [weak self] in
            self?.lineNavigator = nil
            self?.invalidateTextContext()
        }
        keyboardView.typingContextProvider = { [weak self] in
            self?.currentTypingContext() ?? .none
        }
        view.addSubview(keyboardView)

        NSLayoutConstraint.activate([
            keyboardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboardView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        rebuildLayout()
    }

    /// Full rebuild — called when layout, row mode, overrides or the
    /// field's return label change.
    private func rebuildLayout() {
        var base = BaseLayouts.layout(for: config.activeLayoutID, rowMode: config.rowMode, altScheme: config.altScheme)

        if !needsInputModeSwitchKey {
            base = base.removingKey(withID: "globe")
        }
        // Before overrides, so a return key the user relabelled keeps
        // their label.
        if config.returnKeyFollowsField, let label = fieldTraits.returnLabel {
            base = BaseLayouts.relabellingReturn(base, to: label)
        }

        currentLayout = base.applying(overrides: config.overrides)
        updateKeyboardView()
        updateHeight()
    }

    /// Pushes current rows + shift state to the render view.
    /// The render view internally decides whether to rebuild or just update labels.
    private func updateKeyboardView() {
        let rows = currentLayout.visibleRows(
            mode: config.rowMode,
            utilityExpanded: utilityRowExpanded
        )

        keyboardView.longPressDuration = config.longPressDuration
        let priors = LanguagePriorWeights.for(config.activeLayoutID)
        keyboardView.bigramInfluence = priors.bigram
        keyboardView.wordEndInfluence = priors.wordEnd
        keyboardView.splitOnWideScreens = config.splitsOnWideScreens
        keyboardView.splitGap = CGFloat(config.splitGap)

        keyboardView.configure(
            rows: rows,
            scale: config.height.clamped,
            shiftState: shiftState,
            showPopups: config.showKeyPopups,
            showHints: config.showsSwipeHints
        )
    }

    private func updateHeight() {
        guard currentLayout != nil else { return }
        let totalHeight = currentLayout.totalHeight(
            mode: config.rowMode,
            utilityExpanded: utilityRowExpanded,
            scale: config.height.clamped
        )

        // 1. Constrain the System's Root View
        if let constraint = heightConstraint {
            if constraint.constant != totalHeight {
                constraint.constant = totalHeight
            }
        } else {
            heightConstraint = view.heightAnchor.constraint(equalToConstant: totalHeight)
            heightConstraint?.priority = UILayoutPriority(rawValue: 999)
            heightConstraint?.isActive = true
        }

        // 2. Constrain our Custom Keyboard Container
        if let containerConstraint = containerHeightConstraint {
            if containerConstraint.constant != totalHeight {
                containerConstraint.constant = totalHeight
            }
        } else {
            containerHeightConstraint = keyboardView.heightAnchor.constraint(equalToConstant: totalHeight)
            containerHeightConstraint?.isActive = true
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Text Field
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    /// Reads the focused field and, when it asks for something different,
    /// switches to or from the number pad, relabels return and applies
    /// the theme. Cheap when nothing changed, since it runs on every text
    /// change. (The proxy's `documentIdentifier` would tell fields apart,
    /// but some hosts leave it nil, which traps when Swift reads it.)
    private func updateForField(appearing: Bool = false) {
        let traits = FieldTraits(proxy: textDocumentProxy)
        guard appearing || traits != fieldTraits else { return }
        let numberPadChanged = appearing || traits.wantsNumberPad != fieldTraits.wantsNumberPad
        fieldTraits = traits

        // Only when the field starts or stops being numeric, so ABC in a
        // number field keeps the letters while typing there.
        if numberPadChanged {
            if traits.wantsNumberPad && config.opensNumberPadInNumberFields {
                config.activeLayoutID = .numpad
            } else if config.activeLayoutID == .numpad {
                config.activeLayoutID = lettersLayoutID
            }
        }

        view.overrideUserInterfaceStyle = config.theme.interfaceStyle(fieldPrefersDark: traits.prefersDark)
        rebuildLayout()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Feedback
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func playHaptic() {
        guard config.hapticFeedbackEnabled else { return }
        haptic?.impactOccurred()
        haptic?.prepare()
    }

    private func playSound(for action: KeyAction) {
        guard config.soundFeedbackEnabled else { return }
        switch action {
        case .backspace, .deleteWord, .deleteToLineStart, .forwardDelete:
            AudioServicesPlaySystemSound(Self.deleteSoundID)
        case .shift, .capsLock, .switchLayout, .toggleUtilityRow, .nextKeyboard, .dismissKeyboard:
            AudioServicesPlaySystemSound(Self.modifierSoundID)
        default:
            AudioServicesPlaySystemSound(Self.clickSoundID)
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Action Dispatch
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func handleAction(_ action: KeyAction) {
        playHaptic()
        playSound(for: action)

        switch action {

        // ── Basic input ──────────────────────────
        case .character(let c):
            let (text, next) = shiftState.tap(c)
            insertTyped(text, shiftAfter: next)

        case .space:
            let now = CACurrentMediaTime()
            let sinceLastSpace = now - lastSpaceTapTime
            lastSpaceTapTime = now

            if config.typesPeriodOnDoubleSpace,
               DoubleSpacePeriod.applies(textBefore: recentTextBeforeCursor(),
                                         secondsSinceLastSpace: sinceLastSpace) {

                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(". ")

                if !contextBuffer.isEmpty { contextBuffer.removeLast() }
                appendContext(". ")
                // A third quick space types a plain space after the period.
                lastSpaceTapTime = 0

                // Keep the macro buffer in step with the period.
                macroEngine.handleBackspace()
                macroEngine.feedKeystroke(". ")
                if macroEngine.checkTriggerLocally(proxy: textDocumentProxy) {
                    invalidateTextContext()
                }

                if config.shiftsAfterPeriod, shiftState == .off {
                    shiftState = .shifted
                    updateKeyboardView()
                }
            } else {
                textDocumentProxy.insertText(" ")
                appendContext(" ")

                macroEngine.feedKeystroke(" ")
                if macroEngine.checkTriggerLocally(proxy: textDocumentProxy) {
                    invalidateTextContext()
                }
            }
            // Word finished: the user accepted it, so its touches may train
            // the calibration model.
            keyboardView.calibrationCommitPending()

        case .returnKey:
            textDocumentProxy.insertText("\n")
            appendContext("\n")
            keyboardView.calibrationCommitPending()
            macroEngine.resetBuffer() // Newlines break macro context

        case .backspace:
            if !deleteRepeatHasFired {
                textDocumentProxy.deleteBackward()
                noteDeletedOneCharacter()
            }

        // ── Modifiers ────────────────────────────
        case .shift:
            let now = CACurrentMediaTime()
            switch shiftState {
            case .off:
                shiftState = .shifted
            case .shifted:
                // Quick double-tap locks; a slower second tap cancels shift.
                let isDoubleTap = (now - lastShiftTapTime) < Self.capsLockDoubleTapWindow
                shiftState = isDoubleTap ? .capsLock : .off
            case .capsLock:
                shiftState = .off
            }
            lastShiftTapTime = now
            updateKeyboardView()

        case .capsLock:
            shiftState = (shiftState == .capsLock) ? .off : .capsLock
            updateKeyboardView()

        case .switchLayout(let requested):
            let current = config.activeLayoutID
            let target: LayoutID
            switch requested {
            case .standard where current == .symbols || current == .numpad:
                // ABC: back to the letters layout in use before.
                target = lettersLayoutID
            default:
                target = requested
            }
            if target != .symbols && target != .numpad {
                lettersLayoutID = target
            }
            config.activeLayoutID = target
            rebuildLayout()

        // ── Cursor navigation ────────────────────
        case .moveCursorForward:
            textDocumentProxy.adjustTextPosition(byCharacterOffset: 1)
            invalidateTextContext()

        case .moveCursorBackward:
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
            invalidateTextContext()

        case .moveCursorForwardWord:
            cursorEngine.moveForwardByWord(proxy: textDocumentProxy)
            invalidateTextContext()

        case .moveCursorBackwardWord:
            cursorEngine.moveBackwardByWord(proxy: textDocumentProxy)
            invalidateTextContext()

        // ── Deletion ─────────────────────────────
        case .deleteWord:
            cursorEngine.deleteBackwardWord(proxy: textDocumentProxy)
            invalidateTextContext()

        case .deleteToLineStart:
            // Selected text can arrive cut short; the line itself can't.
            let selectedCount = textDocumentProxy.selectedText?.count ?? 0
            let removed = cursorEngine.deleteToLineStart(proxy: textDocumentProxy)
            invalidateTextContext()
            // Copying needs Full Access, and blank space isn't worth
            // replacing the clipboard for.
            if hasFullAccess, !removed.allSatisfy(\.isWhitespace) {
                copyAndSave(removed, message: "Deleted & copied", mayBeCutOff: selectedCount >= 80)
            }

        case .forwardDelete:
            cursorEngine.deleteForward(proxy: textDocumentProxy)
            invalidateTextContext()

        // ── Text manipulation ────────────────────
        case .toggleCase:
            cursorEngine.toggleCase(proxy: textDocumentProxy)
            invalidateTextContext()
            macroEngine.resetBuffer()

        case .shiftTab:
            cursorEngine.shiftTab(proxy: textDocumentProxy)
            invalidateTextContext()

        case .insertMacro(let macroKey):
            macroEngine.executeMacro(named: macroKey, proxy: textDocumentProxy)
            invalidateTextContext()

        // ── Clipboard ────────────────────────────
        case .copy:
            // Tap: copy only. Mark the change as seen so the history panel's
            // next poll doesn't pick this copy up anyway.
            if let text = textDocumentProxy.selectedText, !text.isEmpty {
                UIPasteboard.general.string = text
                clipboardHistory.markCurrentClipboardSeen()
                if text.count >= 80 {
                    showToast("Copied. Long text may be cut off — use system Copy.", warning: true)
                } else {
                    showToast("Copied")
                }
            }

        case .copyAndSave:
            // Swipe down: copy AND save to Klayboard's history.
            if let text = textDocumentProxy.selectedText, !text.isEmpty {
                copyAndSave(text, message: "Copied & saved", mayBeCutOff: text.count >= 80)
            }

        case .paste:
            if let text = UIPasteboard.general.string {
                insertLongText(text)
                invalidateTextContext()
            }

        case .showClipboardHistory:
            showClipboardPanel()

        case .showEmojiPicker:
            showEmojiPanel()

        // ── Row toggle ───────────────────────────
        case .toggleUtilityRow:
            utilityRowExpanded.toggle()
            rebuildLayout()

        // ── System ───────────────────────────────
        case .dismissKeyboard:
            dismissKeyboard()

        case .nextKeyboard:
            advanceToNextInputMode()

        case .none:
            break
        }
    }

    // ── Double-space tracking ────────────────────

    /// Swipe up on a letter key: a capital, or lowercase under caps lock.
    private func handleCaseSwipe(_ letter: String) {
        playHaptic()
        playSound(for: .character(letter))
        let (text, next) = shiftState.swipeUp(letter)
        insertTyped(text, shiftAfter: next)
    }

    /// Inserts typed text, feeds the macro engine and applies the shift
    /// state the keystroke leaves behind. The key labels are only refreshed
    /// when that state changes.
    private func insertTyped(_ text: String, shiftAfter next: ShiftState) {
        let previousShiftState = shiftState
        shiftState = next

        textDocumentProxy.insertText(text)
        appendContext(text)

        macroEngine.feedKeystroke(text)
        if macroEngine.checkTriggerLocally(proxy: textDocumentProxy) {
            invalidateTextContext()
        }

        if shiftState != previousShiftState {
            updateKeyboardView()
        }
    }

    // ── Bigram context & calibration bookkeeping ──

    private func appendContext(_ text: String) {
        contextBuffer.append(text)
        if contextBuffer.count > Self.contextBufferLength {
            contextBuffer = String(contextBuffer.suffix(Self.contextBufferLength))
            contextReachesFieldStart = false
        }
    }

    /// One character before the cursor was deleted by backspace (tap,
    /// hold-to-repeat, or the emoji panel's ⌫). Every path goes through
    /// here so the macro buffer always loses the same character the
    /// document did; otherwise a later keystroke could complete a trigger
    /// out of text that is no longer there and delete the wrong text.
    private func noteDeletedOneCharacter() {
        macroEngine.handleBackspace()
        if !contextBuffer.isEmpty { contextBuffer.removeLast() }
        // A short buffer no longer says what precedes the cursor, unless it
        // already holds everything back to the field start.
        if contextBuffer.count < Self.minimumContextLength && !contextReachesFieldStart {
            contextNeedsResync = true
        }
        keyboardView.calibrationCharacterDeleted()
    }

    /// The text before the cursor changed in a way we can't follow locally
    /// (cursor moved by a tap, word delete, paste, a different field…).
    /// The macro buffer no longer matches the document either, so it is
    /// cleared: a trigger must be typed in one unbroken run to fire.
    private func invalidateTextContext() {
        macroEngine.resetBuffer()
        contextNeedsResync = true
        keyboardView?.calibrationDiscardPending()
    }

    /// Called by the render view at touch-down.
    private func currentTypingContext() -> TypingContext {
        resyncContextIfNeeded()
        return TypingContext(textBefore: contextBuffer, reachesFieldStart: contextReachesFieldStart)
    }

    /// The last few characters before the cursor: our own record of what
    /// we typed, re-read from the document after edits we can't follow.
    private func recentTextBeforeCursor() -> String {
        resyncContextIfNeeded()
        return contextBuffer
    }

    private func resyncContextIfNeeded() {
        guard contextNeedsResync else { return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        contextBuffer = String(before.suffix(Self.contextBufferLength))
        contextReachesFieldStart = before.count <= Self.contextBufferLength
        contextNeedsResync = false
    }

    // ── Trackpad lines ───────────────────────────

    private func makeLineNavigator() -> LineNavigator {
        LineNavigator(before: textDocumentProxy.documentContextBeforeInput ?? "",
                      after: textDocumentProxy.documentContextAfterInput ?? "")
    }

    /// Moves the cursor up (negative) or down by whole lines.
    private func moveCursor(byLines lines: Int) {
        guard lines != 0 else { return }
        if unseenLineStep != nil {
            queuedLineMoves += lines
            return
        }
        guard var navigator = lineNavigator else { return }
        if !navigator.isInStep { navigator = makeLineNavigator() }

        var offset = 0
        var remaining = lines
        var unseen: UnseenLineStep?
        while remaining != 0 && unseen == nil {
            switch navigator.step(up: remaining < 0) {
            case .move(let lineOffset): offset += lineOffset
            case .intoUnseenLine(let step): unseen = step
            }
            remaining -= remaining.signum()
        }
        lineNavigator = navigator

        if offset != 0 {
            textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
            playHaptic()
        }
        if let unseen {
            queuedLineMoves = remaining
            stepIntoUnseenLine(unseen)
        }
    }

    /// Steps over the line break, then waits for the field to report the
    /// new line before moving along it to the column.
    private func stepIntoUnseenLine(_ step: UnseenLineStep) {
        unseenLineStep = step
        let startBefore = textDocumentProxy.documentContextBeforeInput ?? ""
        textDocumentProxy.adjustTextPosition(byCharacterOffset: step.offset)
        pollUnseenLine(step, startBefore: startBefore, attempt: 1)
    }

    private func pollUnseenLine(_ step: UnseenLineStep, startBefore: String, attempt: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.unseenLinePollInterval) { [weak self] in
            guard let self else { return }
            let before = self.textDocumentProxy.documentContextBeforeInput ?? ""
            let after = self.textDocumentProxy.documentContextAfterInput ?? ""
            let crossed = before != startBefore && step.hasCrossed(before: before)
            if !crossed && attempt < Self.unseenLinePollLimit {
                self.pollUnseenLine(step, startBefore: startBefore, attempt: attempt + 1)
                return
            }

            let finalMove = crossed ? step.columnOffset(after: after) : step.correction(before: before)
            if finalMove != 0 {
                self.textDocumentProxy.adjustTextPosition(byCharacterOffset: finalMove)
            }
            if crossed { self.playHaptic() }
            self.unseenLineStep = nil

            // The field's copy lags the final move, so apply it to the
            // new navigator's text by hand.
            guard self.lineNavigator != nil else {
                self.queuedLineMoves = 0
                return
            }
            let text = Array(before + after)
            let cursor = min(max(before.count + finalMove, 0), text.count)
            self.lineNavigator = LineNavigator(before: String(text[..<cursor]),
                                               after: String(text[cursor...]),
                                               preferredColumn: step.column)
            let queued = self.queuedLineMoves
            self.queuedLineMoves = 0
            // Past the last line, further moves down have nowhere to go.
            if queued < 0 || (queued > 0 && crossed) {
                self.moveCursor(byLines: queued)
            }
        }
    }

    /// textDidChange / selectionDidChange fire for external edits and cursor
    /// taps, but also (later) for our own insertions. The proxy may still be
    /// a keystroke or two behind us, so if its context matches our buffer
    /// minus its last 0–2 characters it is our own typing and is ignored.
    private func checkContextConsistency() {
        guard !contextNeedsResync else { return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let consistent = (0...2).contains { k in
            let tail = String(contextBuffer.dropLast(k))
            return !tail.isEmpty && before.hasSuffix(tail)
        }
        if !consistent { invalidateTextContext() }
    }

    // ── Delete key repeat ────────────────────────

    private func startDeleteRepeat() {
        deleteRepeatCount = 0
        deleteRepeatHasFired = false

        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.deleteRepeatHasFired = true
            self.textDocumentProxy.deleteBackward()
            self.noteDeletedOneCharacter()

            self.deleteRepeatCount = 0
            self.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.deleteRepeatCount += 1
                if self.deleteRepeatCount > 5 {
                    self.cursorEngine.deleteBackwardWord(proxy: self.textDocumentProxy)
                    self.invalidateTextContext()
                } else {
                    self.textDocumentProxy.deleteBackward()
                    self.noteDeletedOneCharacter()
                }
            }
        }
    }

    private func stopDeleteRepeat() {
        deleteTimer?.invalidate()
        deleteTimer = nil
        deleteRepeatCount = 0
        deleteRepeatHasFired = false
    }

    // ── Copying ────────────────────────────────

    /// Puts text on the clipboard and in Klayboard's history, and says so.
    private func copyAndSave(_ text: String, message: String, mayBeCutOff: Bool) {
        UIPasteboard.general.string = text
        switch clipboardHistory.add(text) {
        case .tooLarge:
            showToast("Copied, but too long to save to history.", warning: true)
        case .added, .empty:
            if mayBeCutOff {
                showToast("\(message). Long text may be cut off — use system Copy.", warning: true)
            } else {
                showToast(message)
            }
        }
    }

    // ── Clipboard Panel ────────────────────────

    private func showClipboardPanel() {
        guard clipboardHistoryView == nil else { return }

        clipboardHistory.pollClipboard()
        let cv = ClipboardHistoryView(items: clipboardHistory.recentItems, hasFullAccess: hasFullAccess)
        cv.delegate = self
        coverKeys(with: cv)
        clipboardHistoryView = cv
    }

    // ── Emoji Picker ────────────────────────

    private func showEmojiPanel() {
        guard emojiPickerView == nil else { return }
        let ev = EmojiPickerView(frame: .zero)
        ev.delegate = self
        coverKeys(with: ev)
        emojiPickerView = ev
    }

    /// Panels take the keyboard's whole area, so no key edges show around
    /// them.
    private func coverKeys(with panel: UIView) {
        panel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panel)
        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.topAnchor.constraint(equalTo: view.topAnchor),
            panel.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    // ── Toast Overlay ─────────────────────────

    /// Shows a brief overlay message at the top of the keyboard.
    /// - Parameters:
    ///   - message: The text to display.
    ///   - warning: If true, uses a longer display duration and amber tint.
    private func showToast(_ message: String, warning: Bool = false) {
        // Remove any existing toast immediately
        toastLabel?.removeFromSuperview()

        let label = UILabel()
        label.text = message
        label.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        // Black on orange keeps warning text readable (white on orange is
        // well under 4.5:1).
        label.textColor = warning ? .black : .label
        label.backgroundColor = warning
            ? UIColor.systemOrange.withAlphaComponent(0.92)
            : UIColor.panelFill
        label.textAlignment = .center
        label.numberOfLines = 2
        label.layer.cornerRadius = 8
        label.layer.masksToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false

        // Padding via content insets isn't available on UILabel,
        // so wrap in a container or just add spacing to the text.
        // Keeping it simple: use a fixed-height constraint.
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            label.heightAnchor.constraint(greaterThanOrEqualToConstant: 32)
        ])

        toastLabel = label

        // Fade in, and read it out for VoiceOver.
        label.alpha = 0
        UIView.animate(withDuration: 0.15, delay: 0, options: .curveEaseOut) { label.alpha = 1 }
        UIAccessibility.post(notification: .announcement, argument: message)

        // Auto-dismiss
        let duration: TimeInterval = warning ? 3.0 : 1.2
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard self?.toastLabel === label else { return }
            UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseIn, animations: { label.alpha = 0 }) { _ in
                label.removeFromSuperview()
                if self?.toastLabel === label { self?.toastLabel = nil }
            }
        }
    }
}

// ─────────────────────────────────────────────
// MARK: - Emoji Picker Delegate
// ─────────────────────────────────────────────

extension KeyboardViewController: EmojiPickerViewDelegate {
    func emojiPickerDidSelect(emoji: String) {
        textDocumentProxy.insertText(emoji)
        emojiPickerView?.recordUse(of: emoji)
        invalidateTextContext()
    }

    func emojiPickerDidTapBackspace() {
        textDocumentProxy.deleteBackward()
        noteDeletedOneCharacter()
    }

    func emojiPickerDidDismiss() {
        emojiPickerView?.removeFromSuperview()
        emojiPickerView = nil
    }
}

// ─────────────────────────────────────────────
// MARK: - Clipboard History Delegate
// ─────────────────────────────────────────────

extension KeyboardViewController: ClipboardHistoryViewDelegate {
    func clipboardHistoryDidSelect(text: String) {
        insertLongText(text)
        clipboardHistoryDidDismiss()
        invalidateTextContext()
    }

    /// Inserts text through the document proxy in fixed-size chunks.
    /// UITextDocumentProxy.insertText can silently truncate very long
    /// strings in some host apps. Chunking avoids the limit entirely.
    private func insertLongText(_ text: String) {
        let chunkSize = 200
        var remaining = text[...]
        while !remaining.isEmpty {
            let chunk = remaining.prefix(chunkSize)
            textDocumentProxy.insertText(String(chunk))
            remaining = remaining.dropFirst(chunk.count)
        }
    }

    func clipboardHistoryDidDismiss() {
        clipboardHistoryView?.removeFromSuperview()
        clipboardHistoryView = nil
    }

    func clipboardHistoryDidClear() {
        clipboardHistory.clearAll()
        clipboardHistoryView?.updateItems([])
    }

    func clipboardHistoryDidRemove(text: String) {
        clipboardHistory.remove(text)
    }
}
