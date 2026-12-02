import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

private let bounds = CGRect(x: 0, y: 25, width: 1600, height: 1000)
private let space = SpaceID("1")
private let display = DisplayID(1)

/// A BSP Space of three windows on display 1, the first focused.
@MainActor
private func makeCore() -> KiwiCore {
    let core = makeTestCore()
    core.tiler.visibleBounds = { _ in bounds }
    for raw in 1...3 {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(raw)),
                    pid: 900_042,
                    appName: "App \(raw)"
                )
            )
        )
    }
    core.execute("set_mode", args: [.string("1"), .string("bsp")])
    core.state.workspaces.assign(space, to: display)
    core.state.workspaces.focus(WindowID(1), in: space)
    core.tiler.settings = core.tiler.settings.hidingEveryBar()
    return core
}

/// A look picker card's rings are the live ring's own layers,
/// chosen by the live rule (#3777): the focused ring wears the
/// look's glow, the unfocused ones only where the look draws them.
@Suite("Look picker card rings (#3777)", .serialized)
@MainActor
struct LookCardRingsTests {
    @Test("The focused ring wears the look's glow")
    func focusedRingGlows() throws {
        let core = makeCore()
        var look = core.tiler.settings
        look.borderStyle.enabled = true
        look.borderStyle.unfocusedEnabled = false
        look.borderStyle.glow = false
        let desk = try #require(core.lookCardDesk(wearing: look))
        // Control: no glow, no bloom.
        let plain = try #require(core.lookCardRings(on: desk, wearing: look))
        #expect(plain.rings.count == 1)
        #expect(plain.rings[0].shape.shadowOpacity == 0)
        look.borderStyle.glow = true
        let glowing = try #require(
            core.lookCardRings(on: desk, wearing: look)
        )
        #expect(glowing.rings[0].shape.shadowOpacity == 1)
        #expect(glowing.rings[0].shape.shadowRadius > 0)
    }

    @Test("Unfocused rings draw only where the look draws them")
    func unfocusedRingsFollowTheLook() throws {
        let core = makeCore()
        var look = core.tiler.settings
        look.borderStyle.enabled = true
        look.borderStyle.unfocusedEnabled = false
        let desk = try #require(core.lookCardDesk(wearing: look))
        #expect(core.lookCardRings(on: desk, wearing: look)?.rings.count == 1)
        look.borderStyle.unfocusedEnabled = true
        #expect(core.lookCardRings(on: desk, wearing: look)?.rings.count == 3)
        look.borderStyle.enabled = false
        #expect(core.lookCardRings(on: desk, wearing: look) == nil)
    }
}
