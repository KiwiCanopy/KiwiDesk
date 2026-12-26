import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's Clipboard side follows the history's own switch
/// (#4167), which no verb of the sides moves.
@Suite("Clipboard side of KiwiHub (#4167)")
@MainActor
struct ClipboardHubSideTests {
    private func settings(_ on: Bool = true) -> ClipboardSettings {
        var out = ClipboardSettings()
        out.isEnabled = on
        return out
    }

    @Test("a verb names the side and never switches it")
    func verbs() async {
        let core = makeTestCore()
        core.clipboard.store = ClipboardDesk().store()
        var opened: [KiwiHubSide] = []
        core.uiBridge.onKiwihubShow = { opened.append($0) }
        func run(_ verb: String, _ args: [JSONValue]) -> String? {
            core.execute(verb, args: args).error
        }
        // Both say where the switch is, not that a side must stay.
        for on in [true, false] {
            let refused = run(
                "kiwihub.set_side",
                [.string("clipboard"), .bool(on)]
            )
            #expect(refused?.contains("Settings") == true)
            #expect(refused?.contains("clipboard.switch_history") == true)
        }
        let off = run("kiwihub.show", [.string("clipboard")])
        #expect(off?.contains("Settings") == true)
        #expect(off?.contains("set_side") == false)
        #expect(opened.isEmpty)
        #expect(!core.isClipboardOn)
        #expect(core.appWide.kiwiHubSides == KiwiHubSides())
        #expect(
            run("kiwihub.set_side_order", [.string("clipboard")]) == nil
        )
        await core.clipboard.start(settings())
        #expect(core.kiwiHubSides.first == .clipboard)
        #expect(run("kiwihub.show", [.string("clipboard")]) == nil)
        #expect(opened == [.clipboard])
    }

    @Test("macOS keeps ⌃⌥B until the history is on")
    func chord() async throws {
        let core = makeTestCore()
        core.clipboard.store = ClipboardDesk().store()
        #expect(core.keys.kiwiHubDoors.off == [.clipboard])
        await core.clipboard.start(settings())
        #expect(core.keys.kiwiHubDoors.off.isEmpty)
        _ = try await core.clipboard.turnOff().value
        #expect(core.keys.kiwiHubDoors.off == [.clipboard])
    }

    @Test("⌃⌥B opens the side after a launch that finds it on")
    func chordAtLaunch() async throws {
        let core = makeTestCore()
        core.clipboard.store = ClipboardDesk().store()
        try core.clipboard.write(settings())
        // As at a start: adopted before anything listens.
        let onSwitch = core.clipboard.onSwitch
        core.clipboard.onSwitch = {}
        core.clipboard.adoptStored()
        core.clipboard.onSwitch = onSwitch
        #expect(core.keys.kiwiHubDoors.off == [.clipboard])
        core.clipboard.launch()
        #expect(core.keys.kiwiHubDoors.off.isEmpty)
        core.clipboard.shutDown()
    }

    @Test("a stored place counts while it is on and shows nothing off")
    func place() {
        let stored = KiwiHubSides(order: ["view", "clipboard"], enabled: [:])
        #expect(!stored.shown.contains(.clipboard))
        #expect(
            stored.shown(clipboardOn: true)
                == [.view, .clipboard, .windows, .shortcuts, .desktops]
        )
        #expect(stored.shown(clipboardOn: false) == stored.shown)
        #expect(
            KiwiHubSides().shown(clipboardOn: true) == KiwiHubSide.allCases
        )
    }

    @Test("the sides' own switch never holds Clipboard")
    func switchIsItsOwn() {
        var sides = KiwiHubSides()
        for on in [false, true] {
            let took = sides.set(.clipboard, on: on)
            #expect(!took)
        }
        #expect(sides == KiwiHubSides())
        #expect(!sides.shown.contains(.clipboard))
    }

    @Test("turning the history on or off moves the side and tells")
    func follows() async {
        let core = makeTestCore()
        core.clipboard.store = ClipboardDesk().store()
        var signals = 0
        core.onAppWideChange = { signals += 1 }
        #expect(!core.kiwiHubSides.contains(.clipboard))
        await core.clipboard.start(settings())
        #expect(core.kiwiHubSides.last == .clipboard)
        #expect(signals == 1)
        // A stop is no switch.
        core.clipboard.stop()
        #expect(core.kiwiHubSides.contains(.clipboard))
        #expect(signals == 1)
    }

    @Test("a retry opens a locked history, and nothing that is off")
    func retry() async {
        let core = makeTestCore()
        await core.retryClipboard().value
        #expect(core.clipboardRecording == .off)
        let desk = ClipboardDesk()
        desk.keys.failReads(errSecInteractionNotAllowed)
        core.clipboard.store = desk.store()
        await core.clipboard.start(settings())
        #expect(await core.clipboardReading() == .unavailable(.key))
        desk.keys.failReads(nil)
        await core.retryClipboard().value
        #expect(core.clipboardRecording == .recording)
        #expect(await core.clipboardReading() == .items([]))
    }
}
