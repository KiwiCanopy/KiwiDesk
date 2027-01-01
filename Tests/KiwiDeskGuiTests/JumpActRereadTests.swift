import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The desk read again after ⌘Q, ⌘H or ⌘W while another side or a
/// carry is up (#3951). Main-actor spend: one model per test.
@Suite("KiwiHub rereads across sides (#3951)")
@MainActor
struct JumpActRereadTests {
    private final class Box {
        var gone = false
        var overview = DesktopsStateTests.overview()
        var reads = 0
        var refused = 0
    }

    private func model(_ box: Box) -> JumpModel {
        let old = JumpStripTests.snapshot
        let model = JumpModel(
            snapshot: old,
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        model.onRefuse = { _ in box.refused += 1 }
        model.desktopsDoors.load = {
            box.reads += 1
            return box.overview
        }
        model.actDoors.landed = { _, _ in box.gone }
        model.loadList = {
            let rest = old.entries.filter { $0.app != "Mail" || !box.gone }
            return (
                JumpSnapshot(entries: rest, here: "1", hereIcon: nil),
                []
            )
        }
        return model
    }

    @Test("a quit landing on Spaces leaves the Windows list too")
    func otherSide() {
        let box = Box()
        let model = model(box)
        model.handle(.act(.quit), repeated: false)
        model.setScope(.spaces)
        box.gone = true
        model.settleActs()
        model.setScope(.windows)
        #expect(model.list.results.map(\.entry.app) == ["Notes", "Notes"])
    }

    @Test("a landing on Spaces reads that side again")
    func sameSide() {
        let box = Box()
        let model = model(box)
        model.setScope(.spaces)
        model.handle(.openSpace, repeated: false)
        model.handle(.act(.close), repeated: false)
        let before = box.reads
        box.gone = true
        model.settleActs()
        #expect(box.reads == before + 1)
    }

    @Test("a landing under a carry is read once the carry ends")
    func underACarry() {
        let box = Box()
        let model = model(box)
        model.setScope(.spaces)
        model.handle(.openSpace, repeated: false)
        model.handle(.act(.close), repeated: false)
        model.handle(.pickUp, repeated: false)
        #expect(model.desktops?.state.isCarrying == true)
        let before = box.reads
        box.gone = true
        model.settleActs()
        #expect(box.reads == before)
        // The side owes the read, and a switch meanwhile owes no
        // second one (#4233).
        model.refreshDesktops()
        #expect(model.desktops?.owesRead == true)
        model.handle(.escape, repeated: false)
        #expect(model.desktops?.state.isCarrying == false)
        #expect(box.reads == before + 1)
        model.settleActs()
        #expect(box.reads == before + 1)
    }

    /// ⌘W pressed again must not reach a Space slid into the place.
    @Test("a Space that went leaves no window of the next selected")
    func slidLine() throws {
        let box = Box()
        box.overview = Self.overview(["1", "2"])
        let model = model(box)
        model.setScope(.spaces)
        model.handle(.openSpace, repeated: false)
        #expect(model.desktops?.state.window != nil)
        box.overview = Self.overview(["2"])
        model.refreshDesktops()
        #expect(model.desktops?.state.window == nil)
        #expect(model.desktops?.state.place != nil)
    }

    @Test("a Space that moved up a line stays selected")
    func movedLine() throws {
        let box = Box()
        box.overview = Self.overview(["1", "2", "3"])
        let model = model(box)
        model.setScope(.spaces)
        let first = try #require(model.desktops?.state.place)
        model.desktops?.state.select(
            window: WindowID(20),
            in: DesktopsPlace(screen: first.screen, line: 1)
        )
        box.overview = Self.overview(["2", "3"])
        model.refreshDesktops()
        #expect(model.desktops?.state.window == WindowID(20))
        #expect(model.desktops?.state.selectedLine?.space == "2")
    }

    private static func overview(_ spaces: [String]) -> DesktopOverview {
        DesktopOverview(
            screens: [
                DesktopsStateTests.screen(
                    spaces.map {
                        DesktopsStateTests.line(
                            $0,
                            [
                                DesktopsStateTests.window(
                                    UInt32($0)! * 10,
                                    "App"
                                )
                            ]
                        )
                    }
                )
            ],
            yours: nil
        )
    }

    @Test("a late answer after the close says nothing")
    func lateAnswer() {
        let box = Box()
        let model = model(box)
        var answer: (@MainActor (JumpActBlock) -> Void)?
        model.actDoors.run = { _, _, refused in answer = refused }
        model.handle(.act(.close), repeated: false)
        model.leave()
        answer?(.noCloseButton)
        #expect(box.refused == 0)
    }
}
