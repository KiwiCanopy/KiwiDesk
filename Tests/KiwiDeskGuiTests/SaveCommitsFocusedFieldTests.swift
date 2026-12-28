import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A value still being typed in a field that commits on blur is part
/// of what a Save or a leave reads (#2584): the request to commit
/// reaches the focused field before the draft is read, whichever
/// window is key and without moving the caret.
///
/// Main-actor spend: one hosted row in an offscreen window per
/// attempt, run-loop spins until each awaited state.
@Suite("A Save commits the field being typed in (#2584)", .serialized)
@MainActor
struct SaveCommitsFocusedFieldTests {
    /// A hosted `StepperRow` bound to the draft's hover delay, with
    /// "1234" typed into its field and the caret still there.
    private struct Typed {
        let model: SettingsModel
        let window: NSWindow
        let editor: NSTextView
    }

    private final class Writes {
        var count = 0
    }

    /// No run loop pass follows the proof of focus, so nothing can
    /// commit the typing before the test asks (#3473) or keep the
    /// field from answering when it does (#4426).
    private func typed(
        _ model: SettingsModel = makeTestModel()
    ) throws -> Typed {
        let original = model.config.settings.mouse.hoverFocusDelayMS
        return try HostedSettingsFields.retrying { wait -> Typed? in
            let writes = Writes()
            // The field and ⌘S as the Settings root mounts them.
            let hosted = try HostedSettingsFields(
                VStack {
                    StepperRow(
                        label: "Delay",
                        value: Binding(
                            get: {
                                model.config.settings.mouse
                                    .hoverFocusDelayMS
                            },
                            set: {
                                writes.count += 1
                                model.config.settings.mouse
                                    .hoverFocusDelayMS = $0
                            }
                        ),
                        in: 0...5000
                    )
                    KeyboardSaveButton(model: model)
                },
                model: model
            )
            hosted.focus(wait: wait)
            // A written number proves the focus; the draft is then
            // put back through the field, to be clean again.
            for number in [original + 1, original] {
                hosted.type("\(number)")
                hosted.request()
                guard writes.count > 0 else {
                    model.config.settings.mouse.hoverFocusDelayMS =
                        original
                    hosted.window.orderOut(nil)
                    return nil
                }
                writes.count = 0
                #expect(
                    model.config.settings.mouse.hoverFocusDelayMS
                        == number
                )
            }
            #expect(!model.isDirty)
            hosted.type("1234")
            let editor = try #require(
                hosted.window.firstResponder as? NSTextView
            )
            #expect(editor.string == "1234")
            #expect(
                model.config.settings.mouse.hoverFocusDelayMS == original
            )
            return Typed(
                model: model,
                window: hosted.window,
                editor: editor
            )
        }
    }

    @Test("A Save reads the typed value")
    func saveCommitsTheField() throws {
        let typed = try typed()
        defer { typed.window.orderOut(nil) }
        typed.model.performPrimarySave()
        #expect(typed.model.config.settings.mouse.hoverFocusDelayMS == 1234)
    }

    /// A typed value alone is an unsaved edit, so closing asks —
    /// through the window's own gate, ahead of its dirty read.
    @Test("Closing with only a typed value asks first")
    func closeAsks() throws {
        let typed = try typed()
        defer { typed.window.orderOut(nil) }
        let controller = SettingsWindowController(model: typed.model)
        #expect(!controller.windowShouldClose(typed.window))
        #expect(typed.model.isDirty)
    }

    /// ⌘S reaches the root's button as a key event, commits, then
    /// runs the Save: with no profile live, Save as New's prompt.
    @Test("⌘S commits the typed value, then saves")
    func keyboardSaveCommitsAndSaves() throws {
        let typed = try typed()
        defer { typed.window.orderOut(nil) }
        #expect(try pressSave(in: typed.window))
        #expect(typed.model.config.settings.mouse.hoverFocusDelayMS == 1234)
        #expect(typed.model.newProfileNamingRequested)
    }

    /// A stored profile's Save is greyed on a clean draft, so ⌘S
    /// commits before it asks whether there is anything to save.
    @Test("⌘S saves a typed value that is the one edit")
    func keyboardSaveOnAGreyedSave() throws {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        let model = makeTestModel(core: core)
        _ = try core.profiles.write(
            Profile(
                name: "p",
                monitorSets: [MonitorSet(monitors: ["Away:100x100"])],
                spaces: [SpaceID("1")],
                spaceModes: [SpaceID("1"): .bsp],
                settings: TilingSettings()
            )
        )
        model.reload()
        model.selectEditTarget("p")
        #expect(model.primarySaveAction == .updateStoredProfile)
        let typed = try typed(model)
        defer { typed.window.orderOut(nil) }
        #expect(!model.primarySaveEnabled)
        #expect(try pressSave(in: typed.window))
        // Committed although Save was greyed; that the Save then
        // runs is the census's pin on `saveFromKeyboard`'s body.
        #expect(model.config.settings.mouse.hoverFocusDelayMS == 1234)
        #expect(model.primarySaveEnabled || !model.isDirty)
    }

    private func pressSave(in window: NSWindow) throws -> Bool {
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: .command,
                timestamp: 0,
                windowNumber: window.windowNumber,
                context: nil,
                characters: "s",
                charactersIgnoringModifiers: "s",
                isARepeat: false,
                keyCode: 1
            )
        )
        return window.performKeyEquivalent(with: event)
    }

    /// Another model's request commits nothing here: a field
    /// answers its own window's Save.
    @Test("A request from another model is ignored")
    func scopedToItsModel() throws {
        let typed = try typed()
        defer { typed.window.orderOut(nil) }
        makeTestModel().commitFocusedField()
        #expect(typed.model.config.settings.mouse.hoverFocusDelayMS != 1234)
    }

    @Test("The commit leaves the caret where it was")
    func caretStays() throws {
        let typed = try typed()
        defer { typed.window.orderOut(nil) }
        typed.model.performPrimarySave()
        #expect(typed.window.firstResponder === typed.editor)
    }
}
