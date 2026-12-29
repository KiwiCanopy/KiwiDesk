import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A master count that arrives with whole settings can leave a
/// window alone in its side, and its hand-set height then divides
/// nothing (#4468).
@Suite("Empty sizes at a settings apply", .serialized)
@MainActor
struct EmptySizeApplyTests {
    private let one = SpaceID("1")
    private let last = WindowID(3)

    private func profile(masters: Int) -> Profile {
        var profile = KeepFixture.profile("Odd")
        profile.spaceModes = [one: .stack]
        profile.settings.stack.masterCount = masters
        return profile
    }

    /// One master, and windows 2 and 3 sharing the stack side with
    /// window 3 set taller by hand.
    private func core() throws -> KiwiCore {
        let core = try KeepFixture.core()
        try core.profiles.save(profile(masters: 1))
        KeepFixture.load("Odd", core)
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.state.workspaces.activate(one)
        for id: UInt32 in 1...3 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
                )
            )
        }
        core.state.workspaces.withSpace(one) {
            $0.windows = [WindowID(1), WindowID(2), self.last]
            $0.stackWeights = [self.last: 2]
        }
        try #require(core.state.workspaces[one]?.mode == .stack)
        return core
    }

    private func weights(_ core: KiwiCore) -> [WindowID: Double]? {
        core.state.workspaces[one]?.stackWeights
    }

    private func save(masters: Int, _ core: KiwiCore) {
        var config = GuiConfig()
        config.settings = core.tiler.settings
        config.settings.stack.masterCount = masters
        config.spaces = [one]
        config.spaceModes = [one: .stack]
        core.applyProfileScopedState(from: config)
    }

    @Test("a Settings Save's master count ends the sizes it empties")
    func saveEndsWeight() throws {
        let core = try core()
        save(masters: 2, core)
        #expect(core.tiler.settings.stack.masterCount == 2)
        #expect(weights(core) == [:])
    }

    @Test("a Settings Save with the same count keeps the sizes")
    func saveKeepsWeight() throws {
        let core = try core()
        save(masters: 1, core)
        #expect(weights(core) == [last: 2])
    }

    @Test("a loaded profile's master count ends the sizes it empties")
    func loadEndsWeight() throws {
        let core = try core()
        KeepFixture.load("Odd", core)
        try #require(weights(core) == [last: 2])
        try core.profiles.write(profile(masters: 2))
        KeepFixture.load("Odd", core)
        #expect(core.tiler.settings.stack.masterCount == 2)
        #expect(weights(core) == [:])
    }

    @Test("a Standard applied again checks its new master count")
    func standardEndsWeight() throws {
        let core = try core()
        func apply(masters: Int) {
            var settings = core.tiler.settings
            settings.stack.masterCount = masters
            core.apply(
                composed: ProfileComposition.Composed(
                    sourceName: "standard",
                    spaces: [one],
                    spaceModes: [one: .stack],
                    assignment: [:],
                    settings: settings,
                    sourceTitle: nil
                ),
                forceRetile: false
            )
        }
        apply(masters: 1)
        core.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.last: 2]
        }
        apply(masters: 1)
        try #require(weights(core) == [last: 2])
        apply(masters: 2)
        #expect(weights(core) == [:])
    }

    /// An undo brings no master count back, so a size it returned
    /// would divide nothing again.
    @Test("an undo after the count changed brings no ended size back")
    func undoKeepsItEnded() throws {
        let core = try core()
        try core.profiles.write(profile(masters: 2))
        KeepFixture.load("Odd", core)
        try #require(weights(core) == [:])
        core.execute("undo_layout")
        #expect(weights(core) == [:])
    }

    @Test("a master count command keeps the undo steps before it")
    func commandKeepsHistory() throws {
        let core = try core()
        let row = core.state.workspaces[one]?.windows
        core.recordingLayoutStep("order") {
            core.state.workspaces.withSpace(one) {
                $0.windows.swapAt(0, 1)
            }
        }
        core.execute("stack.set_master_count", args: [.number(2)])
        try #require(weights(core) == [:])
        try #require(core.state.workspaces[one]?.windows != row)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(core.state.workspaces[one]?.windows == row)
        #expect(weights(core) == [:])
    }

    @Test("a Space held for another profile is not checked")
    func heldSpaceKeepsItsCount() throws {
        let core = try core()
        core.state.heldSpaces[one] = HeldOrigin(
            name: one,
            screen: "gone",
            icon: nil,
            arrangement: .profile("Other")
        )
        core.execute("stack.set_master_count", args: [.number(2)])
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
        #expect(weights(core) == [last: 2])
    }

    /// At the switch the row is still Odd's, sized under Odd's count,
    /// so Wide's count must not judge it.
    @Test("a profile switch ends no size of either profile")
    func switchKeepsWeight() throws {
        let core = try core()
        var wide = profile(masters: 2)
        wide.name = "Wide"
        // `save` would make it the live one, and the load no switch.
        try core.profiles.write(wide)
        KeepFixture.load("Wide", core)
        try #require(core.tiler.settings.stack.masterCount == 2)
        #expect(weights(core) == [last: 2])
        KeepFixture.load("Odd", core)
        #expect(core.tiler.settings.stack.masterCount == 1)
        #expect(weights(core) == [last: 2])
    }
}
