import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Desktop binding's load at a screen report asks through the
/// real monitor-change arm (#3648 ▸ Sitting A ruling 2), driven by
/// the core's own event handler over a pinned Desktop topology.
@Suite("New Screen Setup bound ask (#3648)", .serialized)
@MainActor
struct NewScreenSetupBoundTests {
    private func display(_ id: UInt32, _ name: String) -> Display {
        Display(
            id: DisplayID(id),
            name: name,
            frame: CGRect(x: CGFloat(id) * 100, y: 0, width: 100, height: 100)
        )
    }

    private func pinTopology() {
        NativeSpaces.spacesOverride = [
            NativeSpace(
                id: 11,
                displayUUID: "UUID-A",
                isCurrent: true,
                identity: DesktopIdentity(raw: "STAMP-1")
            )
        ]
        NativeSpaces.mainDisplayUUIDOverride = "UUID-A"
        NativeSpaces.activeSpaceIDOverride = 11
    }

    private func resetTopology() {
        NativeSpaces.spacesOverride = nil
        NativeSpaces.mainDisplayUUIDOverride = nil
        NativeSpaces.activeSpaceIDOverride = nil
    }

    @Test("a binding's load onto screens nobody holds asks with its Desktop")
    func boundLoadAsks() throws {
        defer { resetTopology() }
        pinTopology()
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3648-bound-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        var asks: [NewScreenSetup] = []
        core.onNewScreenSetup = { ask, announcing in
            if announcing, let ask { asks.append(ask) }
        }
        try core.profiles.save(
            Profile(
                name: "Couch",
                monitorSets: [
                    MonitorSet(monitors: ["A:100x100", "B:100x100"])
                ],
                spaceModes: ["1": .bsp],
                settings: TilingSettings()
            )
        )
        core.execute(
            "bind_profile_to_desktop",
            args: [.number(1), .string("Couch")]
        )
        core.handle(.displaysChanged([display(1, "A"), display(2, "C")]))
        #expect(core.profiles.currentName == "Couch")
        #expect(asks.map(\.boundDesktop) == [1])
        #expect(asks.map(\.suggested) == ["Couch"])
    }
}
