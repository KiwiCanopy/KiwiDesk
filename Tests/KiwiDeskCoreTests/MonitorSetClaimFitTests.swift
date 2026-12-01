import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A pick admitting the connected set's count onto the live profile
/// chooses the fit afresh for the order it now stores (#3768), as
/// Use and a load do, or the screens run unfitted until the next
/// screen change.
@Suite("A pick of a new count refits the live order (#3768)", .serialized)
@MainActor
struct MonitorSetClaimFitTests {
    private let laptop = Display(
        id: DisplayID(900_841),
        name: "Laptop",
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982)
    )
    private let wide = Display(
        id: DisplayID(900_842),
        name: "Wide",
        frame: CGRect(x: 1512, y: 0, width: 3440, height: 1440)
    )

    /// Desk knows the wide screen alone and splits Screen 1 of two
    /// in halves above the laptop's floor, so only the wide screen
    /// can be its Screen 1; Home stores the pair laptop first.
    @Test("the live order is the fit of the order the pick stores")
    func pickRefits() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3768f-\(UUID().uuidString)")
        )
        core.handle(.displaysChanged([laptop, wide]))
        var settings = TilingSettings()
        settings.minWindowSizes = MinWindowSizes(all: .square(800))
        settings.displayAreas["2/1"] = ScreenShares(
            areas: [
                ScreenArea(id: 0, x: 0, y: 0, w: 500, h: 1000),
                ScreenArea(id: 1, x: 500, y: 0, w: 500, h: 1000),
            ]
        )
        let pair = [laptop.fingerprint, wide.fingerprint]
        try core.profiles.write(
            Profile(
                name: "Home",
                monitorSets: [MonitorSet(monitors: pair)],
                spaces: ["1"],
                spaceModes: ["1": .bsp],
                settings: TilingSettings()
            )
        )
        try core.profiles.write(
            Profile(
                name: "Desk",
                monitorSets: [MonitorSet(monitors: [wide.fingerprint])],
                spaces: ["1", "2"],
                spaceModes: ["1": .bsp, "2": .bsp],
                settings: settings
            )
        )
        try core.loadProfile(named: "Desk")
        let fitted = [wide.fingerprint, laptop.fingerprint]
        #expect(core.liveScreenOrder.fingerprints == fitted)
        let released = try core.claimMonitorSet(
            MonitorSet(monitors: pair).sortedKey,
            for: "Desk"
        )
        #expect(released == ["Home"])
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.set(matching: pair)?.monitors == pair)
        #expect(core.liveScreenOrder.fingerprints == fitted)
    }
}
