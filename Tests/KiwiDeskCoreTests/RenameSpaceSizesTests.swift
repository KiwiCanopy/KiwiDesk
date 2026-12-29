import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A renamed Space keeps the hand-set sizes of the windows away from
/// it (#4236): the row they left is the same one under a new name.
@Suite("A renamed Space's hand-set sizes (#4362)", .serialized)
@MainActor
struct RenameSpaceSizesTests {
    private let one = SpaceID("1")
    private let mail = SpaceID("mail")
    private let away = WindowID(2)

    /// Windows 1 to 3 in Space 1, a Stack, window 2 resized in it.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-named-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(SpaceID("2"))
        core.state.workspaces.setMode(one, .stack)
        core.state.workspaces.activate(one)
        for id: UInt32 in 1...3 {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.withSpace(one) {
            $0.windows = (1...3).map { WindowID($0) }
            $0.stackWeights = [self.away: 2]
        }
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: pid_t(id), appName: "A\(id)")
    }

    private func expectBack(_ core: KiwiCore) {
        let row = core.state.workspaces[mail]
        #expect(row?.windows == (1...3).map { WindowID($0) })
        #expect(row?.stackWeights == [away: 2])
        #expect(core.state.workspaces[one] == nil)
    }

    @Test("a hidden window comes back to its place and size")
    func hidden() throws {
        let core = makeCore()
        core.handle(.windowHidden(away))
        try #require(core.state.workspaces[one]?.stackWeights == [:])
        core.renameLiveSpaces([one: mail])
        core.handle(.windowCreated(window(2)))
        expectBack(core)
    }

    @Test("a pocketed window comes back to its place and size")
    func pocketed() throws {
        let core = makeCore()
        core.markAsPocketWindow(away, retiling: false)
        core.state.pocketWindow(away)
        try #require(core.state.workspaces[one]?.stackWeights == [:])
        core.renameLiveSpaces([one: mail])
        core.unmarkPocketWindow(away)
        expectBack(core)
    }
}
