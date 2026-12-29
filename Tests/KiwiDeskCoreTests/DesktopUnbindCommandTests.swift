import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `unbind_profile_from_desktop` (#4360): the whole record, one
/// screen count or one screen setup leaves, and nothing loads.
@MainActor
@Suite("Unbinding a Desktop (#4360)", .serialized)
struct DesktopUnbindCommandTests {
    private let stamp = DesktopIdentity(raw: "STAMP-UNBIND")
    private let pair = ["A:1x1", "B:1x1"]

    /// Desktop 1 bound for one screen, for two, and for one setup
    /// of two; `pinned` shows it under its stamp.
    private func seeded(pinned: Bool = true) -> (KiwiCore, DesktopKey) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-unbind-\(UUID().uuidString)")
        )
        core.desktopMemory.topology.pinnedSpaces =
            pinned
            ? [
                NativeSpace(
                    id: 11,
                    displayUUID: "UUID-A",
                    isCurrent: true,
                    identity: stamp
                )
            ] : []
        core.desktopMemory.topology.pinnedMainUUID = "UUID-A"
        core.desktopMemory.topology.pinnedActiveSpace = 11
        let key = DesktopKey.identity(stamp)
        core.desktopBindings[key] = DesktopBinding(
            entries: [
                .init(name: "One", count: 1),
                .init(name: "Two", count: 2),
                .init(name: "Pair", setup: pair, count: 2),
            ],
            desktop: 1
        )
        return (core, key)
    }

    private func unbind(
        _ core: KiwiCore,
        _ args: JSONValue...
    ) -> CommandResponse {
        core.execute("unbind_profile_from_desktop", args: args)
    }

    @Test("a Desktop number alone drops the whole record")
    func all() {
        let (core, key) = seeded()
        let live = core.profiles.currentName
        #expect(unbind(core, .number(1)) == .ok())
        #expect(core.desktopBindings[key] == nil)
        #expect(core.profiles.currentName == live)
        #expect(!unbind(core, .number(1)).isSuccess)
    }

    @Test("a count drops its all-setups entry, a setup its own")
    func scoped() {
        let (core, key) = seeded()
        #expect(unbind(core, .number(1), .number(2)) == .ok())
        #expect(core.desktopBindings[key]?.names == ["One", "Pair"])
        let screens = pair.reversed().map { JSONValue.string($0) }
        #expect(unbind(core, .number(1), screens[0], screens[1]) == .ok())
        #expect(core.desktopBindings[key]?.names == ["One"])
        #expect(unbind(core, .number(1), .string("1")) == .ok())
        #expect(core.desktopBindings[key] == nil)
    }

    @Test("a Desktop not shown now is found by its last number")
    func absentDesktop() {
        let (core, key) = seeded(pinned: false)
        #expect(!unbind(core, .number(2)).isSuccess)
        #expect(unbind(core, .number(1)) == .ok())
        #expect(core.desktopBindings[key] == nil)
    }

    /// Its record still says 3 from before the Desktops moved.
    @Test("a shown Desktop is not found by its old number")
    func staleNumber() {
        let (core, key) = seeded()
        core.desktopBindings[key]?.desktop = 3
        #expect(!unbind(core, .number(3)).isSuccess)
        #expect(core.desktopBindings[key]?.names == ["One", "Two", "Pair"])
    }

    /// The entry left behind is one a Desktop switch would load.
    @Test("an unbind loads no profile")
    func loadsNothing() throws {
        let (core, key) = seeded()
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        try core.persistProfile(named: "Alpha", modes: nil)
        try core.persistProfile(named: "Zed", modes: nil)
        try #require(core.profiles.currentName == "Zed")
        core.desktopBindings[key] = DesktopBinding(
            entries: [
                .init(name: "Alpha", count: 1), .init(name: "Two", count: 2),
            ],
            desktop: 1
        )
        #expect(unbind(core, .number(1), .number(2)) == .ok())
        #expect(core.desktopBindings[key]?.names == ["Alpha"])
        #expect(core.profiles.currentName == "Zed")
        // The control: a binding applied here does load it.
        let switched = core.applyDesktopBinding(
            in: core.stampedDesktopSnapshot(),
            cause: .event
        )
        #expect(switched == "Alpha")
    }

    @Test("what names no binding is refused and drops nothing")
    func refusals() {
        let (core, key) = seeded()
        let before = core.desktopBindings[key]
        #expect(!unbind(core).isSuccess)
        #expect(!unbind(core, .number(0)).isSuccess)
        #expect(!unbind(core, .number(1), .number(3)).isSuccess)
        #expect(!unbind(core, .number(1), .number(2), .number(2)).isSuccess)
        #expect(!unbind(core, .number(1), .string("")).isSuccess)
        #expect(!unbind(core, .number(1), .string("Z:1x1")).isSuccess)
        #expect(DesktopBinding.sameStored(core.desktopBindings[key], before))
    }
}
