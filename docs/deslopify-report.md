# Deslopify report: Klayboard

## Summary

Klayboard is a custom iOS keyboard for power typists: a keyboard extension (`KlayboardExtension`) plus a container app (`Klayboard`) for onboarding and settings. It is live on the App Store, so changes here reach people's everyday typing.

There have been three passes:

- **First pass (27 November 2026).** It found the serious problems in the **text-expansion (macro) engine**, which could delete typed text, and in **data shared between the app and the keyboard**, where clearing clipboard history in the app could be undone. Both are fixed.
- **Second pass (15 December 2026).** This one closes a round of feature and UX work: swipe-up capitals, space and return reaching into the letter row, and the UX audit fixes. The code it found was clean. There were no new swallowed errors, `TODO`s, secrets or compiler warnings, and only one dead field. It made the following changes:
  - fixed one typing bug in the new space-reach code (contractions)
  - fixed one accessibility bug (red text under the contrast target)
  - removed the dead field
  - split the two largest files along their class boundaries

After the second report, you answered its questions. Those changes are listed under "Decisions acted on".

- **Third pass (23 December 2026).** This one covers the action bar keys (« », Aa, TAB, copy, paste, delete word) and backspace, after « » and delete-word were reported to stop working after several presses. They stopped at the edge of a line. That is fixed, along with four related bugs. The rest of the app wasn't reviewed again.

**Totals across all passes:**
- 145 tests, up from none. Some came with feature work between passes.
- 18 bugs fixed, plus 2 build-config problems.
- 11 behaviour-preserving cleanups.

Nothing is Critical in the security sense: the app has no network code and no accounts.

**Scope**
- Change level: **Clean and fix**. Safe cleanup, tests and bug fixes go ahead; unclear intent comes back as a question; UX ideas are proposed, not built.
- Critical flows:
  - typing itself, including touch targeting
  - **gestures and accents**
  - **macros and clipboard**
  - **settings sync** from the app to the keyboard
- Git: all work is on `deslopify/2026-12-15`, one commit per change. Nothing is pushed or merged.
- `FullProjectSource.txt` and `mergecode.py` are untouched and ignored by git.
- UX conventions and deliberate exceptions are recorded in `.ux-profile.md`:
  - iOS title case for buttons
  - hit targets that follow the keyboard's own geometry
  - one-step removal of single items

**Not covered:** the hit-testing code in `KeyboardRenderView` that works directly on touches. The models behind it (`TouchModel`, `BigramModel`, the word-end table, and the reach of space and return) are now tested. Neither pass ran the app in dark mode or with VoiceOver driving it.

## How to run and verify

- **App and keyboard:** open `Klayboard.xcodeproj` and run the `Klayboard` scheme. Then add the keyboard in Settings → General → Keyboard → Keyboards → Add New Keyboard.
- **Tests:** run `scripts/test.sh`. It defaults to the "iPhone 17" simulator; pass another name to change it, e.g. `scripts/test.sh "iPhone Duo"`. All 82 tests pass.
- **Word-end table:** `python3 scripts/build_word_end_table.py count_1w.txt` regenerates `KlayboardExtension/WordEndTable.swift` from Peter Norvig's word-frequency list.

## Inventory

| | |
|---|---|
| Stack | Swift, UIKit, programmatic UI (no storyboards). Xcode project with file-system-synchronised groups: new files in `Klayboard/` and `KlayboardExtension/` join their target automatically. Files in `Shared/` are listed in the project by hand. |
| Targets | <ul><li>`Klayboard`: the container app, iOS 17.6+.</li><li>`KlayboardExtension`: the keyboard, iOS 15.6+.</li><li>`Shared/` is compiled into both.</li></ul> |
| Storage | App Group `group.com.GeekyZeke.Klayboard` UserDefaults: `userConfiguration` (JSON), `clipboardHistory`, `emojiRecents`, touch calibration, onboarding flags. |
| Network / external services | None. |
| Keyboard pieces | <ul><li>`KeyboardViewController`: actions and text tracking.</li><li>`KeyboardRenderView`: layout, hit testing and gestures.</li><li>`KeyView`, `KeyPopupView`, `VariantPickerView`.</li><li>`TouchModel`, `BigramModel` with `WordEndTable`.</li><li>`MacroEngine`, `CursorEngine`, `ClipboardHistory`, `AccentVariants`, `SplitLayout`.</li><li>The emoji and clipboard panels.</li></ul> |
| App screens | <ul><li>Onboarding: 5 pages in `Klayboard/Onboarding/`.</li><li>Settings.</li><li>Customize Keys.</li><li>The macro editor sheet.</li></ul> |

## Changes made

### Third pass (23 December 2026)

| Change | Kind | What and why |
|---|---|---|
| Keep the action bar keys working at line edges and on selected text | **Bug fix** | Bugs 14, 16, 17 and 18. |
| Move backspace's hold-to-repeat into `DeleteRepeater` | **Bug fix** | Bug 15. The timer code left `KeyboardViewController`, so it can be tested. |
| Build both tools rows from one function | Cleanup (behaviour-preserving) | The Standard and Coding rows were copies that differed only in what « » and the last key do. |
| Share one copy routine between copy, copy and save, and delete line | Cleanup (behaviour-preserving) | The long-text warning was written out in three places. |
| Remove `longPressActionHandler` | Cleanup (behaviour-preserving) | It did the same as `actionHandler`. |

### Second pass (15 December 2026), oldest first

| Commit | Kind | What and why |
|---|---|---|
| Add swipe-up capitals and let space reach into the letter row | Feature | <ul><li>Swipe up on a letter types its capital, or lowercase under caps lock.</li><li>Space and return can claim touches near the bottom of the letter row. Space reaches further when the word typed so far has probably ended.</li><li>The Coding layout turns this down.</li></ul> |
| Fix UX audit findings across the app and keyboard | UX | Covers confirmations, the macro editor sheet, onboarding layout, opaque panels, one accent colour, type and motion scales, and VoiceOver names. See the commit message for the full list. |
| Record iOS UX conventions and audit exceptions | Docs | Adds `.ux-profile.md`. |
| Remove the never-applied swipe-up field from key overrides | Cleanup (behaviour-preserving) | `UserOverride.newswipeUpAction` was saved but nothing ever set or applied it. Applying it would also have fought the new swipe-up capitals. A test checks that settings saved with the field still load. |
| Split onboarding into one file per page | Cleanup (behaviour-preserving) | <ul><li>One file of ~1,270 lines became seven files under `Klayboard/Onboarding/`.</li><li>The shared colours and button are in `OnboardingStyle.swift`.</li><li>The only code change is dropping file-private access so the pages can share the style.</li></ul> |
| Move the key, popup and accent picker views into their own files | Cleanup (behaviour-preserving) | `KeyboardRenderView.swift` went from ~1,280 to ~950 lines. The code moved unchanged. |
| Stop contractions from narrowing the space bar's reach | **Bug fix** | Bug 11. |
| Make red error and delete text readable at 4.5:1 | **Bug fix** | Bug 12. |

### Decisions acted on (15 December 2026)

| Commit | Kind | What and why |
|---|---|---|
| Load saved settings forgivingly and back up anything skipped | **Data safety** | Question 1. A setting that can't be read falls back to its own default, and an unreadable macro or custom key is skipped on its own. When anything is skipped, the original saved data is copied once to `userConfiguration.unreadableBackup` before the app can save over it. Four tests cover this. |
| Remove the unused Cut action | Cleanup | Question 2. A saved key customization that named it would now be skipped on load. |
| Add an Active switch to the macro editor | Feature | Question 3. Turned-off macros say "Off" in the Settings list as well as being dimmed. The trigger's styling now measures emoji correctly. |
| Save key edits when switching keys or leaving Customize Keys | Behaviour change | Question 5. It uses the same rules as Save Key. An empty main character is not saved. VoiceOver announces the save. Also fixes "1 custom key, returning them" in Reset All. |
| Fill only one button at a time on the onboarding Enable step | UX | Recommendation 7. "Open Settings" is filled until the user has been to Settings, then "Next" is. The plain button's accent text is deepened to 4.8:1 on cream. |
| Keep Settings accents from turning grey after a sheet closes | **Bug fix** | Bug 13. |

### First pass (27 November 2026), oldest first

| Commit | Kind | What and why |
|---|---|---|
| Ignore local source-bundling helper files | Config | Keeps `FullProjectSource.txt` and `mergecode.py` out of git. |
| Add characterisation tests for keyboard logic | Tests | See "Tests added". |
| Remove unused code and per-user Xcode files | Cleanup (behaviour-preserving) | <ul><li>Deleted `spacebarRowWithToggle`, `AppConstants.feedbackChanged`, `ClipboardHistory.removeItem(at:)` / `isEmpty` / `count`, `TouchModel.resetCalibration()`, and a duplicated file header.</li><li>Stopped tracking `xcuserdata/`.</li></ul> |
| Share override matching and the clipboard storage key | Cleanup (behaviour-preserving) | <ul><li>Five hand-copied checks for whether an override applies to a layout became `UserOverride.applies(to:)` / `targets(_:in:)`.</li><li>The clipboard storage key moved to `AppConstants`.</li></ul> |
| Fix README project name and document the tests | Docs | The README said `.xcworkspace`; there's only `.xcodeproj`. |
| Rename EmojiPickerViewDelegate.swift | Cleanup (behaviour-preserving) | The file holds `EmojiPickerView`. |
| Fix macros firing on deleted / moved-away text | **Bug fix** | Bug 1. |
| Fix long and overlapping macro triggers | **Bug fix** | Bugs 2 and 3. |
| Fix clipboard history reappearing after "Clear" | **Bug fix** | Bug 4. |
| Fix key customizer ignoring the Grouped scheme | **Bug fix** | Bug 5. |
| Fix case toggle stuck on one-letter words | **Bug fix** | Bug 6. |
| Fix 5-row mode widening the Coding spacebar | **Bug fix** | Bug 7. |
| Match the extension's version to the app | Config fix | The extension was 1.5 (build 2) inside app 1.6 (build 1); now both are 1.6 (1). |
| Remove launch-screen setting for a missing storyboard | Config fix | `UILaunchScreen` in the plist already provides the launch screen. |
| Let constraints size the keyboard during rotation / fold | Cleanup | Code set a frame on a view that is laid out by constraints. |
| Small UX improvements (agreed) | UX | See the UX section. |
| Fix the Markdown layout's missing icon | **Bug fix** | Bug 8. |

## Bugs found

| # | Severity | What happens | Where | Status |
|---|---|---|---|---|
| 1 | **High** | Macros could delete text you typed. With a macro like `zz`:<ol><li>Type `hi zq`.</li><li>**Hold** backspace to delete `zq`.</li><li>Type `z`.</li></ol>The keyboard deleted your `z` *and the space*. The same happened after tapping elsewhere in the text. | `KeyboardViewController` | **Fixed** (checked by hand) |
| 2 | Medium | Macro triggers longer than 15 characters never fired. | `MacroEngine` | **Fixed** (test) |
| 3 | Medium | When two triggers overlapped (`ab` and `cab`), which one fired varied from launch to launch. | `MacroEngine` | **Fixed** (test) |
| 4 | Medium | "Clear Clipboard History" in the app was undone by the next copy made with the keyboard. | `ClipboardHistory` | **Fixed** (test) |
| 5 | Medium | With the Grouped scheme on, Customize Keys showed Familiar symbols, and saving a key replaced its Grouped symbol. | `KeyCustomizationViewController` | **Fixed** |
| 6 | Low | The `Aa` key on a one-letter word could never get back to lowercase. | `CursorEngine.toggleCase` | **Fixed** (test) |
| 7 | Low | In 5-row mode the Coding layout's spacebar got wider, squeezing the symbol keys. | `BaseLayouts.layout(for:)` | **Fixed** (test) |
| 8 | Low | The "switch to Markdown" key and Settings row used an icon name that doesn't exist, so both were blank. | `BaseLayouts`, `SettingsViewController` | **Fixed** (test) |
| 9 | Low | Reused Settings cells could show a switch on the wrong row. | `SettingsViewController` | **Fixed** |
| 10 | Low | In Customize Keys, the keyboard covered the edit fields. | `KeyCustomizationViewController` | **Fixed** |
| 11 | Medium | After "don't", "it's" or "we'll", space reached less far into the letter row just as the word ended. The letters after the apostrophe were read as a one-letter word, and one-letter words other than "a" and "I" rarely end. Fast typists aiming at space after a contraction were more likely to hit a letter. | `WordEndContext` in `BigramModel.swift` | **Fixed** (test) |
| 12 | Low | Red text measured about 3.2:1 against its background, under the 4.5:1 target. This covered:<ul><li>error messages in the macro editor and Customize Keys</li><li>the red Clear and Reset to Default buttons</li><li>the Settings clear row</li><li>the white-on-red Delete History button</li></ul>They now use the darker red iOS shows with Increase Contrast on (about 5:1). | App and keyboard | **Fixed** (checked on simulator) |
| 13 | Low | After adding or editing a macro, "Add Macro" and the selected scheme's icon stayed grey instead of terracotta. The list reloads while the sheet is still up, when iOS dims the page's tint, and those rows copied the dimmed colour. | `SettingsViewController` | **Fixed** (checked on simulator) |
| 14 | **High** | «, » and delete-word stopped working after several presses. At the edge of a line, iOS reports no text on that side of the cursor, and the keys took that as the end of the field. » stalled at every line end. Delete-word stalled at a line start in some fields. They now step over the line break. Swiping down on delete-word at the start of a line joins it to the line above. | `CursorEngine` | **Fixed** (tests, checked on simulator) |
| 15 | Medium | Backspace could swallow a tap, or keep deleting with no finger down. Two overlapping presses left the earlier press's timer running, and so could a key redraw in the middle of a press. Found by reading the code; it wasn't reproduced by hand. | `KeyboardViewController`, `KeyboardRenderView` | **Fixed** (test for overlapping presses) |
| 16 | Medium | With text selected, the action bar keys treated the selection as if it weren't there. Bold and the Markdown snippets replaced it, Aa changed the wrong text, and delete-word and forward delete removed more than the selection. Bold now wraps it, Aa changes its case, and the delete keys remove only the selection. A selection of 80 characters or more is left alone by bold and Aa, because iOS may report it cut short. Shift-tab does nothing while text is selected. | `CursorEngine`, `MacroEngine` | **Fixed** (tests, bold and Aa checked on simulator) |
| 17 | Low | The Markdown link key put the cursor after the `]` instead of between the brackets. | `BuiltInMacros` in `BaseLayouts.swift` | **Fixed** (test) |
| 18 | Low | Copy with nothing selected and paste with an empty clipboard, or either without Full Access, did nothing and gave no reason. A short message now says why. | `KeyboardViewController` | **Fixed** ("Select text to copy" checked on simulator) |

## Questions for you

**From the third pass: what should holding an action bar key do?** Left as it is for now (your answer, 23 December 2026). Today, holding one for 0.2 seconds (the long-press setting) does the same as swiping down, once, and then the key ignores the rest of that press. So a slightly slow press on delete-word deletes everything back to the start of the line, and now also replaces the clipboard. A slow press on « or » moves one character instead of one word. The alternative, if it comes up again: holding «, » or delete-word repeats the tap action, as backspace does, and the swipe-down actions stay on the swipe.

All five questions from the second pass are answered:

1. **Forgiving settings loading:** done.
2. **Cut action:** deleted.
3. **Macro on/off:** the editor now has an Active switch.
4. **Customization covers only the default layout:** kept as it is for now.
5. **Customize Keys and unsaved edits:** edits now save automatically when you switch keys, and also when you go back.

One related point is open: the backup from question 1 has no way to be restored from the app yet. It exists so a future version, or a support step, can recover macros that a bad update made unreadable.

## Tests added

The third pass added 14 tests. They cover word moves and deletes in fields that report only the current line, every action bar key that changes text while text is selected, cursor placement for links, and backspace's hold-to-repeat. The table below lists the suites as of the second pass.

The tests live in `Tests/KlayboardCoreTests` and run with `scripts/test.sh`. A small `Package.swift` compiles the same source files the keyboard ships, so the tests run the keyboard's own code.

| Suite | Covers |
|---|---|
| Macro engine (8) | expansion, partial triggers, backspace, reset, disabled macros, named Markdown macros and cursor placement, long triggers, overlapping triggers |
| Cursor engine (12) | word jumps, delete word, delete to line start, case cycling (including one-letter words), shift-tab |
| Key icons (1) | every SF Symbol a key uses exists |
| Layouts and overrides (9) | 5/6-row visibility, toggle key injection, spacebar width, heights, removing the globe key, per-layout overrides, symbol schemes |
| Wide-screen split (8) | when to split, width cap, gap setting, where rows split, equal spacebar halves, no keys lost |
| Saved configuration (9) | round trip, settings saved before the split option, settings saved with the retired swipe-up field, one bad setting, one missing setting, unreadable macros and custom keys skipped and backed up, unreadable data backed up, gap and height limits |
| Clipboard history (6) | ordering, de-duplication, the 15-item cap, empty or oversized items, relaunch, clear from the app sticks |
| Accents and context (4) | variant sets, shifted forms (ß → ẞ), bigram context |
| Swipe up for the other case (6) | capitals, one-shot shift used up, lowercase under caps lock, taps unchanged, only letter keys qualify, explicit swipe-up actions win |
| Word-end prior (6) | classifying the text before the cursor (including contractions), table shape, finished words versus prefixes, space odds, Coding layout weights |
| Space and return reach (5) | neutral reach covers the gap, reach grows at word ends and shrinks mid-word, cap on reach, return stays conservative |
| VoiceOver key names (2) | every key on every layout has a spoken name, without symbol codes |
| Macro editor (6) | empty and duplicate triggers, empty expansions, edits keep identity and on/off state, switching a macro on and off |

## Remaining cleanup

| Item | Why not done | Effort |
|---|---|---|
| Swift 6 concurrency warnings (~40 with strict checking, mostly timers in the keyboard and onboarding) | They do no harm today, since everything runs on the main thread, and they only appear with stricter checks on. Fixing them touches the timer code in the typing path, so it's best as its own change. | Medium |
| No tests for the touch-level hit testing in `KeyboardRenderView` | It works directly on `UITouch`. The models it calls are tested now, but the glue needs a refactor before it can be. | Medium |
| `SettingsViewController.swift` (~710 lines) and `KeyCustomizationViewController.swift` (~630 lines) | Both are one class each with clear sections, so splitting them helps less than the two splits done. A natural next step is moving cell classes and table sections into extensions in separate files. | Small |

## UX/UI recommendations

These are ordered by impact on the critical flows. `.ux-profile.md` records what the audit should treat as deliberate.

| # | Issue | Suggested change | Effort | Status |
|---|---|---|---|---|
| 1 | Macros were added and edited in a two-field alert. | <ul><li>Done: a sheet with labelled fields, validation and a discard prompt.</li><li>Done since: the Active switch.</li><li>Still open: multi-line expansions (the field is single-line, so signatures or addresses can't hold line breaks), and a warning for triggers that would fire during normal typing, such as `a` or `the`.</li></ul> | Medium | **Partly done** |
| 2 | "Clear Clipboard History" gave no feedback. | The row shows the number of items and turns into "Clipboard History Is Empty". | Small | **Done** |
| 3 | Customize Keys used an emoji badge and blocking alerts. | Inline label and errors. | Small | **Done** |
| 4 | The split keyboard used a fixed gap. | A Gap slider in Settings. | Small–medium | **Done** |
| 5 | Copy and cut warnings were long. | Shortened. | Small | **Done** |
| 6 | The onboarding Enable page button changed its label. | Always "Next". | Small | **Done** |
| 7 | The onboarding Enable step showed two filled buttons ("Open Settings" and "Next"), so neither stood out. | "Open Settings" is filled until the user has been to Settings, then "Next". The other is a plain text button. | Small | **Done**, checked in simulator |
| 8 | Every font in the app is a fixed size, so people who set larger text in iOS see no change. | Use text styles (`.preferredFont(forTextStyle:)` with `adjustsFontForContentSizeCategory`) in Settings, the macro editor, Customize Keys and onboarding body text. Key labels on the keyboard would stay fixed, as the iOS keyboard's do. Onboarding needs checking at the largest sizes because some pages don't scroll. | Medium–large | Open |
| 9 | Customize Keys dropped unsaved edits when you switched keys. | Edits save on switching keys and on going back. | Small | **Done**, checked in simulator |
