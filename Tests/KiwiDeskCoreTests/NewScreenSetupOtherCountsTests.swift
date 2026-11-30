import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The New Screen Setup window's greyed list of profiles saved for
/// other counts (#3648) names each count a profile knows, and never
/// count 0, which a profile saved while no screen was known keeps
/// (#3644): it fits no screens anyone connects.
@Suite("New Screen Setup other counts (#3644)", .serialized)
@MainActor
struct NewScreenSetupOtherCountsTests {
    @Test("a profile that knows no screen is listed under no count")
    func zeroCountIsUnlisted() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-other-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        try core.profiles.save(
            Profile(
                name: "Bare",
                monitorSets: [],
                spaceModes: ["1": .bsp],
                settings: TilingSettings()
            )
        )
        try core.profiles.save(
            Profile(
                name: "Dual",
                monitorSets: [MonitorSet(monitors: ["A:1x1", "B:1x1"])],
                spaceModes: ["1": .bsp],
                settings: TilingSettings()
            )
        )
        core.handle(
            .displaysChanged([
                Display(
                    id: DisplayID(1),
                    name: "C",
                    frame: CGRect(x: 0, y: 0, width: 100, height: 100)
                )
            ])
        )
        let others = core.newScreenSetupOtherCounts()
        #expect(others.map(\.count) == [2])
        #expect(others.map(\.names) == [["Dual"]])
    }
}
