import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A count admitted with its arrangement (#3768) stores each pin at
/// the number its screen holds in the stored set, which may be in
/// another order than the one the arrangement was shown in.
@Suite("An admitted count's pins follow their screens (#3768)")
@MainActor
struct AdmittedCountPinsTests {
    private func profile() throws -> (Profile, [SpaceID]) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3768-pins-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(
            .displaysChanged([
                Display(
                    id: DisplayID(1),
                    name: "LAPTOP",
                    frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
                )
            ])
        )
        core.execute("save_profile", args: [.string("Desk")])
        let desk = try core.profiles.read(name: "Desk")
        let spaces = desk.orderedSpaces
        try #require(spaces.count >= 2)
        return (desk, spaces)
    }

    private func slot(_ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: 3, number: number)!
    }

    /// Shown twin, twin, laptop; stored twin, laptop, twin. The
    /// second twin is Screen 2 shown and Screen 3 stored, which a
    /// crossing by fingerprint alone would fold onto Screen 1.
    @Test("the k-th twin shown is the k-th twin stored")
    func twinsKeepTheirCopy() throws {
        var (desk, spaces) = try profile()
        let twin = "TWIN:1920x1080"
        let laptop = "LAPTOP:1440x900"
        desk.upsert(
            MonitorSet(monitors: [twin, laptop, twin]),
            arrangement: [spaces[0]: slot(2), spaces[1]: slot(3)],
            shownIn: ScreenOrder([twin, twin, laptop])
        )
        let pins = desk.spaceMonitorMap.view(count: 3)
        #expect(pins[spaces[0]] == slot(3))
        #expect(pins[spaces[1]] == slot(2))
    }

    @Test("an arrangement shown in the stored order is kept as is")
    func sameOrderKeepsTheNumbers() throws {
        var (desk, spaces) = try profile()
        let order = ["A:100x100", "B:100x100", "C:100x100"]
        desk.upsert(
            MonitorSet(monitors: order),
            arrangement: [spaces[0]: slot(3), spaces[1]: slot(1)],
            shownIn: ScreenOrder(order)
        )
        let pins = desk.spaceMonitorMap.view(count: 3)
        #expect(pins[spaces[0]] == slot(3))
        #expect(pins[spaces[1]] == slot(1))
    }
}
