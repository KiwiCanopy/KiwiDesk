import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's Clipboard side follows the history's own switch
/// (#4167), and until Settings has that switch no verb names it.
@Suite("Clipboard side of KiwiHub (#4167)")
@MainActor
struct ClipboardHubSideTests {
    private func settings(_ on: Bool = true) -> ClipboardSettings {
        var out = ClipboardSettings()
        out.isEnabled = on
        return out
    }

    @Test("the list of sides leaves out Clipboard alone")
    func heldBack() {
        // A new side fails to compile here until it is ruled on.
        for side in [KiwiHubSide.windows, .shortcuts, .view, .desktops] {
            switch side {
            case .windows, .shortcuts, .view, .desktops:
                #expect(KiwiHubSide.allCases.contains(side))
            case .clipboard: break
            }
        }
        #expect(!KiwiHubSide.allCases.contains(.clipboard))
        #expect(KiwiHubSide(named: "clipboard") == nil)
        #expect(KiwiHubSide(named: "view") == .view)
    }

    @Test("every verb takes clipboard for an unknown side")
    func verbs() {
        let core = makeTestCore()
        var opened: [KiwiHubSide] = []
        core.uiBridge.onKiwihubShow = { opened.append($0) }
        func run(_ verb: String, _ args: [JSONValue]) -> String? {
            core.execute(verb, args: args).error
        }
        let calls: [(String, (String) -> [JSONValue])] = [
            ("kiwihub.show", { [.string($0)] }),
            ("kiwihub.set_side", { [.string($0), .bool(true)] }),
            ("kiwihub.set_side_order", { [.array([.string($0)])] }),
        ]
        for (verb, args) in calls {
            let error = run(verb, args("clipboard"))
            #expect(error != nil)
            #expect(error == run(verb, args("dock")))
        }
        #expect(opened.isEmpty)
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
            KiwiHubSides().shown(clipboardOn: true)
                == KiwiHubSide.allCases + [.clipboard]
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
        await core.retryClipboard()
        #expect(core.clipboardRecording == .off)
        let desk = ClipboardDesk()
        desk.keys.failReads(errSecInteractionNotAllowed)
        core.clipboard.store = desk.store()
        await core.clipboard.start(settings())
        #expect(await core.clipboardReading() == .unavailable(.key))
        desk.keys.failReads(nil)
        await core.retryClipboard()
        #expect(core.clipboardRecording == .recording)
        #expect(await core.clipboardReading() == .items([]))
    }
}
