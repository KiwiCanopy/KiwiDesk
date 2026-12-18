import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// ⇧⌘⇥ once ⌘⇥ opens KiwiHub (#3952): macOS answers that chord
/// first, so the keyboard tap takes it and hands it to the panel.
@Suite("KiwiHub steps back with ⇧⌘⇥ (#3952)", .serialized)
@MainActor
struct JumpCommandTabBackTests {
    private typealias Rig = JumpReleasePanelTests.Rig

    private func opened() -> Rig {
        let rig = Rig()
        rig.held = .command
        rig.press("cmd+tab")
        rig.turn()
        rig.becomeKey()
        rig.draw()
        return rig
    }

    @Test("opened with ⌘⇥, the key the tap takes is ⇧⌘⇥")
    func theTapTakesIt() {
        let rig = opened()
        defer { rig.end() }
        #expect(
            rig.controller.panel?.kiwiHubBack == MacOSChords.switcherBack
        )
        #expect(rig.controller.panel?.kiwiHubSide == .windows)
    }

    @Test("it steps to where ⌘⇥ came from, held as well")
    func itStepsBack() {
        for repeated in [false, true] {
            let rig = opened()
            defer { rig.end() }
            let start = rig.controller.currentModel?.list.tile
            rig.controller.toggleLastApp()
            #expect(rig.controller.currentModel?.list.tile != start)
            rig.controller.deliverBackChord(repeated: repeated)
            #expect(rig.controller.currentModel?.list.tile == start)
            #expect(rig.picks.isEmpty)
        }
    }

    @Test("after a step back, letting go of ⌘ switches")
    func lettingGoPicks() {
        let rig = opened()
        defer { rig.end() }
        rig.controller.deliverBackChord(repeated: false)
        rig.held = []
        rig.controller.panel?.sendEvent(
            JumpReleasePanelTests().flagsChanged([])
        )
        rig.settle()
        #expect(rig.picks == [.jump])
    }
}
