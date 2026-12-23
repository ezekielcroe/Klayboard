# Klayboard roadmap to version 2

Drafted 16 December 2026, after the 1.6 deslopify and UX audit work (branch `deslopify/2026-12-15`). This is a planning document. Nothing in it is built yet unless marked.

## What Klayboard is for

Klayboard is for people who want to type faster than the system keyboard allows, in fewer taps, with nothing changed behind their back. It doesn't autocorrect, rephrase or predict. The keyboard's job is to put the character you aimed for on screen, and to give you shortcuts you set up yourself.

## Rules

Every version 2 feature has to pass all three rules. A feature that breaks one is out, however many taps it would save.

1. **Four gestures only:** tap, swipe down, tap and hold, and swipe up. Tap and hold includes holding and then sliding, as the accent picker and the space bar trackpad do. There are no diagonal swipes, no sideways swipes on keys, and no glide typing.
2. **No input you didn't set up.**
   - The keyboard never inserts text or changes case on its own.
   - Anything automatic is a setting you switch on, or a shortcut you defined (a macro, or a key customisation).
   - There's no automatic bracket or quote pairing.
3. **Spell-check is the only correction, and it only highlights.**
   - It marks a word that may be misspelled.
   - It never suggests a replacement and never changes the word.

### Decisions on version 1 behaviour

| Behaviour | Decision |
|---|---|
| Holding then sliding: the accent picker, the space bar trackpad | Is part of tap and hold. Stays. |
| Double space types ". ", and turns shift on after it | Each becomes a separate option in Settings (built 16 December 2026, both on by default for now). The default for new users is still open (see "Open questions"). |
| The space bar trackpad moving between lines | Is part of tap and hold: dragging up or down moves a line, sideways moves a character. Built 16 December 2026. Because the space bar sits at the bottom of the screen, holding the finger a little below where the trackpad started keeps moving down a line at a time, faster further down (17 December 2026). |
| Letter statistics deciding near-misses between neighbouring keys, and how far space and return reach into the letter row | Stays. This handles fingers landing between keys. It acts before a character appears and never changes a word or what you meant. |

### Out of scope

- autocorrect, auto-replace, and any AI rewriting or rephrasing
- glide typing (sliding across letters to spell a word)
- a word-suggestion or prediction bar
- automatic bracket, quote or Markdown pairing
- diagonal or sideways swipes on keys
- cloud sync of any kind; moving data between devices uses files you export yourself

## Platform limits to design around

- **No text selection.** The keyboard API (`UITextDocumentProxy`) can move the cursor, insert text and delete backwards, but it can't select text. Shift-and-drag selection can't be built.
- **No drawing in the host app.** A keyboard can't underline words inside the text field. A spell-check mark has to appear on the keyboard.
- **Full Access.** The keyboard reads settings, macros and custom keys from the shared App Group, and that needs Full Access. Without it, the keyboard types but uses defaults. Features that depend on settings should say so in the app.
- **Fixed height.** The keyboard's height is limited, so new strips or rows take space from the keys.
- **Limited view of the text.** The keyboard only sees a short stretch of text either side of the cursor (`documentContextBeforeInput` / `AfterInput`). Moving the cursor by line has to be estimated from that text.

## Gesture map

Each key has four slots. Planned slots are in *italics*. "Assignable" means you choose the action in Customize Keys.

| Key | Tap | Swipe down | Tap and hold | Swipe up |
|---|---|---|---|---|
| Letters | letter | symbol (Familiar or Grouped scheme) | accent picker | capital (lowercase under caps lock) |
| Numbers | digit | symbol | — | *assignable: a third character* |
| Space | space | *double-space options live in Settings, not here* | trackpad | dismiss keyboard |
| Backspace | delete one character | *assignable, e.g. delete word* | repeat; becomes word delete after about a second | *assignable, e.g. delete to line start* |
| Return | return; *label follows the field (Send, Search, Go)* | *assignable* | — | *assignable* |
| Shift | shift; double tap for caps lock | *assignable* | — | *assignable* |
| 123, emoji | number pad (123), emoji panel | Symbols on 123 (built); *assignable* on emoji | — | *assignable* |
| Word jump « » | move one word | move one character | same as swipe down, once; *could repeat instead, left for now* | *move one line up (« ) or down (» )* |
| Other utility keys (Aa, TAB, copy, paste, delete word, layout switch) | their action | their second action (bold, shift-tab, copy and save, clipboard history, delete to line start and copy) | same as swipe down, once; *could repeat instead, left for now* | *assignable* |

## Version 2.0: fewer taps for everyday typing

### 2.0.1 Double-space and auto-shift become options

**Status: built (16 December 2026).** Settings → Typing has "Double-Space Period" and "Capitalize After Period"; the second is dimmed while the first is off. Both default to on, so existing behaviour is unchanged until the open question is settled. The double-space check now reads the text before the cursor instead of the keyboard's own record of the last two keys, which was cleared by backspace, cursor moves, emoji and paste. That record was why the period sometimes didn't appear. The window between the two spaces is 0.8 seconds, up from 0.5. Tests: `DoubleSpacePeriodTests`, `versionTwoSettingsRoundTrip`.

- **What:** two switches in Settings.
  - "Double space types a full stop"
  - "Capitalise after a full stop", which applies only after the double-space full stop
- **Why:** rule 2. Both are input the keyboard chooses on its own.
- **Where:**
  - `KeyboardViewController.handleAction(.space)`
  - two new fields on `UserConfiguration`
  - two rows in `SettingsViewController`
- **Effort:** small.
- **Done when:** with both off, double space types two spaces and shift stays as it was. Tests cover both switches.

### 2.0.2 The keyboard reads the text field

**Status: partly built (16 December 2026).**
- Built: the number pad (number, decimal and one-time-code fields; ABC returns to letters). It is also a layer you can open anywhere by tapping 123; swipe down on 123 opens Symbols instead. Coding's #+= key became a 123 key that works the same way. From the pad, swipe down on ABC for Symbols, and from Symbols, swipe down on ABC for the pad. Holding these keys does nothing extra, so a slow tap still switches normally. VoiceOver offers the swipe as an action on each key. (Changed 17 December 2026: the pad was first on the swipe and Symbols on the tap, which felt backwards in use.) Also built: the return label, and a dark keyboard when the field asks for one (with the theme on Automatic). Each has a switch in Settings → Text Fields, on by default.
- Not built: email and URL keys (judged unnecessary, since swipe down already reaches `@ . /`), and password-field handling.
- iOS never shows a custom keyboard in phone fields, so those keep the iOS keypad whatever Klayboard does.
- The number pad decision is made when a field starts or stops being numeric. `documentIdentifier` can't be used to tell fields apart: some hosts return nil, which traps in Swift.

The keyboard currently ignores the field's `keyboardType`, `returnKeyType`, `textContentType` and `spellCheckingType`. These change which keys appear and never insert anything. Each is a setting, on by default.

| Item | Behaviour | Effort |
|---|---|---|
| Email and URL fields | `@`, `.` and `/` move to the main layer, replacing less useful keys for that field | Small |
| Number, decimal, phone and one-time-code fields | A large numpad layer opens | Medium |
| Return label | Shows Send, Search, Go, Next or Done to match the field | Small |
| Password fields (`isSecureTextEntry`, `textContentType` password) | Typing isn't added to clipboard history or checked against macro triggers | Small |

**Where:**
- `KeyboardViewController` (`textWillChange` / `viewWillAppear` read the proxy's traits)
- `BaseLayouts` (field-specific rows)
- `KeyboardRenderView` (the return label)

**Done when:** each field type shows the expected keys in a test host app, and switching between fields switches the keys back.

### 2.0.3 Macros as a full shortcut system

All of this is text you write yourself.

| Item | Behaviour | Effort |
|---|---|---|
| Multi-line expansions | The editor's expansion field becomes a multi-line text view | Small |
| Placeholders | `{date}`, `{time}`, `{clipboard}` and `{cursor}` inside an expansion. `{cursor}` uses the cursor offset that the Markdown macros already use. Date and time formats are a setting. | Medium |
| Undo an expansion | One backspace straight after an expansion removes it and puts the trigger back. Only the next keystroke qualifies. | Small |
| Macro panel | A tap on a utility key (or a slot you assign) opens a searchable list of macros, like clipboard history. A tap inserts the expansion. | Medium |
| Warning for risky triggers | The editor warns when a trigger is a common word or one or two letters (`a`, `the`, `in`). It still allows saving. | Small |
| Export and import | Macros (and custom keys) export to a text file and import back, merging on trigger | Small |

**Where:**
- `MacroEngine`
- `MacroEditorViewController`
- `MacroDefinition` and `MacroValidation` in `Shared/KeyboardDataStructures.swift`
- a new panel view in `KlayboardExtension/`

### 2.0.4 Assignable swipe slots and editing actions

**Status: forward delete built as a fixed slot (16 December 2026).** Swipe up on the delete-word key in the tools row deletes the character after the cursor. It isn't assignable yet. It does nothing when the host reports no text after the cursor: Safari's text areas, for one, stop their context at the end of the line, and deleting without seeing the character could remove the one before the cursor instead.

- **What:** Customize Keys can put an action, a phrase or a macro on any key's free swipe-down or swipe-up slot, as listed in the gesture map.
- **New actions:**
  - forward delete
  - delete to end of line
  - cursor up one line
  - cursor down one line
- **Defaults:** suggested defaults that you can change:
  - backspace: swipe down deletes a word, swipe up deletes to the start of the line
  - word-jump keys: swipe up moves a line
- **Why:** this is the main way to add speed while keeping to four gestures. It also replaces holding backspace for about a second before word delete starts.
- **Where:**
  - `UserOverride` can currently hold only single characters on tap and swipe down. It needs to hold any `KeyAction` and gain a swipe-up field.
  - The never-used `newswipeUpAction` was removed in 1.6. A new field should be applied in `KeyboardLayout.applying(overrides:)`, with a test.
  - The key list in Customize Keys needs to allow modifier and utility keys.
- **Data safety:**
  - New fields go into the forgiving loader in `UserConfiguration.init(from:)`, so older settings still load.
  - Any new `KeyAction` cases follow the rule that an unreadable custom key is skipped, not fatal.
- **Effort:** medium.
- **Done when:**
  - Each assignable slot can be set and cleared.
  - A swipe on a slot with nothing assigned does nothing.
  - Swipe-up capitals on letters are unaffected.

## Version 2.x: precision and feedback

### Spell-check highlighting

- **What:** when a word ends (space, return or closing punctuation), the keyboard checks it with `UITextChecker` (on-device, no network). If the word is unknown, the keyboard marks it.
- **Where the mark appears:** one of two placements, still to decide.
  - On the space bar, which has no label today: show the last word there, underlined when it's unknown. It costs no extra height.
  - In a thin strip above the keys. It's easier to notice but takes height.
- **Hold the marked word** to add it to your own dictionary (`UITextChecker.learnWord`). The app lists added words so you can remove them.
- **Off by default** on the Coding layout and in fields whose `spellCheckingType` is `.no`. There's a setting per layout.
- **Never:** suggestions, replacements, or any change to the word.
- **Note:** many apps already draw iOS's own red underline whichever keyboard is in use. Klayboard's mark adds the most in apps that don't.
- **Effort:** medium.

### Fast-typing reach

- **What:** space reaches a little further into the letter row while you're typing fast, measured by the time between taps.
- **Where:** `TouchModel` and `lowerKey(claiming:below:context:)` in `KeyboardRenderView`. This builds on the reach from 1.6, which is capped at 0.22 of a key's height.
- **Effort:** medium. Tests go alongside the existing "Space and return reach" suite.

### Visible calibration

- **What:** a page in the app showing how far each key's learned touch point has moved from its centre, with a reset per key and for all keys.
- **Where:** the calibration offsets `TouchModel` keeps in the App Group.
- **Effort:** medium.

### Local typing stats

- **What it measures:**
  - words per minute
  - how often you press backspace
  - how often you use swipes, macros and the trackpad
- **Privacy:** numbers only; no text is stored. They live in the App Group, with a reset button.
- **Effort:** medium.

### Practice drills

- **What:** short drills in the app for swipe symbols, swipe-up capitals and your macros, timed so you can see progress.
- **Effort:** medium.

### Per-layout customisation

- **What:** Customize Keys edits any layout, not only the current default.
- **Effort:** small to medium.

## Version 3: bigger builds

| Item | Notes | Effort |
|---|---|---|
| Your own row or layer | Build a row of your most-used characters, phrases and actions, shown on demand | Large |
| Full iPad layout | A layout sized for iPad, with the utility row and split options | Medium–large |
| Hardware keyboard toolbar | With a hardware keyboard attached, a slim bar with the utility row, macro panel and clipboard | Medium |
| Other letter arrangements | Colemak and Dvorak as alternative layouts | Small |
| Dynamic Type | Text styles in Settings, the macro editor, Customize Keys and onboarding. Keyboard key labels stay fixed. See the deslopify report. | Medium–large |

## Open questions

1. **Double-space defaults.** When 2.0.1 ships, should "Double space types a full stop" and "Capitalise after a full stop" start on or off for new users? Existing users could keep their current behaviour (both on) either way.
2. **Spell-check placement.** Should the mark go on the space bar or in a strip above the keys?
3. **Swipe-slot defaults.** Should backspace and the word-jump keys ship with the suggested actions, or start empty?
4. **Placeholder syntax.** Is `{date}` the right style? Should a literal `{` need escaping?
5. **Stats.** How long should they be kept, and should they be shown in the app only or also on the keyboard?

## For whoever builds this

- Keep the rules section up to date when a decision changes, and add the decision to the table under "Decisions on version 1 behaviour".
- Run `scripts/test.sh` before each commit.
- Colours come from `Shared/Palette.swift` (slate with one bronze accent, 22 December 2026). `KeyView` and `SplitLayout` moved to `Shared/` so the preview in Settings draws the same keys as the keyboard; a change to either shows in both. `swift scripts/make-icon.swift` redraws the app icon.
- New logic in `Shared/` or the keyboard engines should be added to `Package.swift` so the tests compile it.
- Check UI changes against `.ux-profile.md`, and run the UX audit before calling a screen done.
- Record bugs and cleanup in `deslopify-report.md` as before.
