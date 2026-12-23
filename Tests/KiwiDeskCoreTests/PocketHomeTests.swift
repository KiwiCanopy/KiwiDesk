import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where the pocketed window lives (#2446): in no Space across a
/// profile switch.
@Suite("Pocket home", .serialized)
@MainActor
struct PocketHomeTests {
    private let one = WindowID(1)
    private let two = WindowID(2)

    private func makeCore() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-pocket-home-\(UUID().uuidString)"
                )
        )
    }

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [],
            spaces: ["1", "2"],
            spaceModes: ["1": .bsp, "2": .bsp],
            settings: TilingSettings()
        )
    }

    private func create(_ core: KiwiCore, _ id: WindowID) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: id,
                    pid: 900_000 + pid_t(id.raw),
                    appName: "App\(id.raw)",
                    title: "Window \(id.raw)"
                )
            )
        )
    }

    /// B records the window in Space 2, so B's restore wants to
    /// file it there; the pocket keeps it out.
    @Test("a profile switch files no pocketed window")
    func profileSwitchFilesNoPocketedWindow() {
        let core = makeCore()
        let a = profile("A")
        let b = profile("B")
        core.apply(profile: a, cause: .event)
        create(core, two)
        create(core, one)
        core.state.workspaces.add(one, to: "1")
        core.apply(profile: b, cause: .event)
        core.state.workspaces.add(one, to: "2")
        core.apply(profile: a, cause: .event)

        core.state.apply(.windowFocused(one))
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocketedWindows == [one])

        core.apply(profile: b, cause: .event)
        #expect(core.state.workspaces.space(of: one) == nil)
        #expect(core.state.pocketedWindows == [one])
    }
}
