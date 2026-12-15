import Testing
@testable import KlayboardCore

@Suite("VoiceOver key names")
struct KeyAccessibilityTests {

    @Test func everyKeyOnEveryLayoutHasAName() {
        for id in LayoutID.allCases {
            let layout = BaseLayouts.layout(for: id, rowMode: .sixRows)
            for key in layout.rows.flatMap(\.keys) {
                #expect(!key.accessibilityName.isEmpty, "\(id) \(key.id)")
                #expect(!key.accessibilityName.hasPrefix("sf:"), "\(id) \(key.id)")
            }
        }
    }

    @Test func iconKeysAreNamedByAction() {
        let keys = Dictionary(uniqueKeysWithValues:
            BaseLayouts.layout(for: .standard, rowMode: .sixRows).rows.flatMap(\.keys).map { ($0.id, $0) })
        #expect(keys["shift"]?.accessibilityName == "shift")
        #expect(keys["bksp"]?.accessibilityName == "delete")
        #expect(keys["space"]?.accessibilityName == "space")
        #expect(keys["copy"]?.accessibilityName == "copy")
        #expect(keys["tab"]?.accessibilityName == "tab")
        #expect(keys["q"]?.accessibilityName == "q")
    }
}

@Suite("Macro editor")
struct MacroEditorTests {

    let existing = [MacroDefinition(trigger: "@@", expansion: "me@example.com")]

    @Test func emptyTriggerAsksForOne() {
        #expect(MacroValidation.triggerError("", existing: existing, editing: nil) != nil)
        #expect(MacroValidation.triggerError("  ", existing: existing, editing: nil) != nil)
    }

    @Test func duplicateTriggerIsCaught() {
        #expect(MacroValidation.triggerError("@@", existing: existing, editing: nil) != nil)
        #expect(MacroValidation.triggerError(";sig", existing: existing, editing: nil) == nil)
    }

    @Test func editingAMacroMayKeepItsOwnTrigger() {
        #expect(MacroValidation.triggerError("@@", existing: existing, editing: existing[0].id) == nil)
    }

    @Test func emptyExpansionAsksForText() {
        #expect(MacroValidation.expansionError("") != nil)
        #expect(MacroValidation.expansionError("hi") == nil)
    }

    @Test func editKeepsIdentityAndEnabledState() {
        let off = MacroDefinition(trigger: "@@", expansion: "a", isEnabled: false)
        let edited = off.replacing(trigger: "@@@", expansion: "b")
        #expect(edited.id == off.id)
        #expect(edited.isEnabled == false)
        #expect(edited.trigger == "@@@")
        #expect(edited.expansion == "b")
    }

    @Test func editCanSwitchAMacroOnAndOff() {
        let on = MacroDefinition(trigger: "@@", expansion: "a")
        let off = on.replacing(trigger: "@@", expansion: "a", isEnabled: false)
        #expect(off.id == on.id)
        #expect(off.isEnabled == false)
        #expect(off.replacing(trigger: "@@", expansion: "a", isEnabled: true).isEnabled)
    }
}
