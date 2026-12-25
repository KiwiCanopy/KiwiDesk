import AppKit
import KiwiDeskCore
import Observation
import SwiftUI
import Testing

@testable import KiwiDesk

/// KiwiHub's panel body reads no held key and no pointer lift, by
/// any spelling (#4016, gui.md): a body evaluated under Observation
/// tracking and then every `JumpInput` change must not invalidate it.
/// The scope switch, which does read ⌘, is the control that the
/// tracking sees a read at all.
@MainActor
@Suite("KiwiHub's panel body tracks no input")
struct JumpPanelInputTrackingTests {
    private static func model() -> JumpModel {
        let entries = (1...4).map { id in
            JumpEntry(
                target: .window(WindowID(UInt32(id))),
                pid: pid_t(id),
                app: "App \(id)",
                title: "",
                space: "1",
                spaceIcon: nil,
                status: .shown,
                movesHere: true
            )
        }
        return JumpModel(
            snapshot: JumpSnapshot(
                entries: entries,
                here: "1",
                hereIcon: nil,
                swapsInHere: true
            ),
            icons: [:],
            rowCap: 8,
            pointer: .zero
        )
    }

    /// Every input change a key or the pointer makes.
    private static func feed(_ model: JumpModel) {
        model.latchOpener(.command)
        model.noteModifiers(.option)
        model.noteModifiers([.command, .shift])
        model.noteModifiers([.control])
        model.noteHover(.row(1), pointer: CGPoint(x: 1, y: 1))
        model.noteHover(.tile(0), pointer: CGPoint(x: 2, y: 2))
        model.clearHover()
        model.noteModifiers([])
    }

    /// Whether `read` tracks anything `feed` then changes.
    private static func invalidated(
        _ model: JumpModel,
        by read: () -> Void
    ) -> Bool {
        let flag = Flag()
        withObservationTracking(read) { flag.fired = true }
        feed(model)
        return flag.fired
    }

    /// `onChange` runs synchronously inside the write, on this
    /// actor; the box only satisfies its `@Sendable` signature.
    private final class Flag: @unchecked Sendable {
        var fired = false
    }

    private static func panel(_ model: JumpModel) -> JumpPanelView {
        JumpPanelView(
            model: model,
            presence: PanelPresence(reduceMotion: true),
            width: JumpPanelView.width
        )
    }

    @Test("the Windows side's panel body tracks no input")
    func windowsBodyTracksNone() {
        let model = Self.model()
        let panel = Self.panel(model)
        #expect(!Self.invalidated(model) { _ = panel.body })
    }

    @Test("the Shortcuts side's panel body tracks no input")
    func shortcutsBodyTracksNone() {
        let model = Self.model()
        model.setScope(.shortcuts)
        let panel = Self.panel(model)
        #expect(!Self.invalidated(model) { _ = panel.body })
    }

    @Test("the Clipboard side's panel body tracks no input")
    func clipboardBodyTracksNone() async {
        let rig = ClipboardSideRig([ClipboardSideRig.item()])
        await rig.open()
        let panel = Self.panel(rig.model)
        #expect(!Self.invalidated(rig.model) { _ = panel.body })
    }

    /// Handed on by the Desktops and View bodies, which no case here
    /// evaluates (#4269).
    @Test("the layer's keys track no input")
    func layerKeysTrackNone() {
        let model = Self.model()
        #expect(!Self.invalidated(model) { _ = model.layerKeys })
    }

    @Test("the scope switch, which draws ⌘'s chords, does track it")
    func controlTracksCommand() {
        let model = Self.model()
        let switcher = JumpScopeSwitch(model: model)
        #expect(Self.invalidated(model) { _ = switcher.body })
    }
}
