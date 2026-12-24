import Foundation
import Testing

@testable import KiwiDeskCore

/// `desktop_change`'s #888 display dimension: which display
/// switched, and to which Desktop — both read from the handler's
/// one topology snapshot.
///
/// Serialized, synchronous bodies: see `DesktopAuthorityTests`;
/// the fixture is `DesktopAuthorityFixture.swift`.
@Suite("desktop_change display dimension (#888)", .serialized)
@MainActor
struct DesktopEventTests {
    private func makeEventCore() -> (
        core: KiwiCore,
        events: () -> [(KiwiNotification, JSONValue)]
    ) {
        let core = makeAuthorityCore()
        connectAuthority(
            core,
            [
                authorityDisplay(1, "A"),
                authorityDisplay(2, "B", x: 100),
            ]
        )
        pinTwoDisplays(core)
        core.desktopMemory.lastDisplaySpaces = [
            "UUID-A": 10, "UUID-B": 20,
        ]
        var events: [(KiwiNotification, JSONValue)] = []
        core.bus.addSink { events.append(($0, $1)) }
        return (core, { events })
    }

    private func data(
        in events: [(KiwiNotification, JSONValue)]
    ) -> [String: JSONValue]? {
        guard
            let (_, data) = events.last(where: {
                $0.0 == .desktopChange
            }),
            case .object(let payload) = data
        else { return nil }
        return payload
    }

    /// Emits from the same pair the handler threads: one
    /// snapshot, and the diff taken once against the core's
    /// stamped reading.
    private func emit(_ core: KiwiCore) {
        let snapshot = core.desktopMemory.topology.desktopSnapshot()
        core.emitDesktopChange(
            snapshot,
            changed: core.switchedDisplays(in: snapshot).changed
        )
    }

    @Test("A secondary switch names its screen and Desktop")
    func secondaryDimension() {
        let (core, events) = makeEventCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 21
        )
        emit(core)
        let payload = data(in: events())
        #expect(payload?["screen"] == .number(2))
        #expect(payload?["main"] == .bool(false))
        #expect(payload?["desktop"] == .number(4))
    }

    @Test("A main switch is Screen 1 here")
    func mainDimension() {
        let (core, events) = makeEventCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 11,
            secondaryCurrent: 20
        )
        emit(core)
        let payload = data(in: events())
        #expect(payload?["screen"] == .number(1))
        #expect(payload?["main"] == .bool(true))
        #expect(payload?["desktop"] == .number(2))
    }

    @Test("A repeated notification reports the main display")
    func repeatedNotification() {
        let (core, events) = makeEventCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        emit(core)
        let payload = data(in: events())
        #expect(payload?["screen"] == .number(1))
        #expect(payload?["desktop"] == .number(1))
    }

    /// Under a profile numbering B first, the main screen A is
    /// Screen 2, so `screen` and `main` answer apart (#3647).
    private func numberRightToLeft(_ core: KiwiCore) throws {
        try core.profiles.write(
            Profile(
                name: "Desk",
                monitorSets: [
                    MonitorSet(monitors: ["B:100x100", "A:100x100"])
                ],
                spaces: ["1"],
                spaceModes: ["1": .bsp],
                settings: TilingSettings()
            )
        )
        try core.loadProfile(named: "Desk")
    }

    @Test("screen is Screen N, apart from main")
    func screenIsTheNumber() throws {
        let (core, events) = makeEventCore()
        try numberRightToLeft(core)
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 21
        )
        emit(core)
        #expect(data(in: events())?["screen"] == .number(1))
        #expect(data(in: events())?["main"] == .bool(false))
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 11,
            secondaryCurrent: 21
        )
        emit(core)
        #expect(data(in: events())?["screen"] == .number(2))
        #expect(data(in: events())?["main"] == .bool(true))
    }

    @Test("a repeat names the main screen's number, not 1")
    func repeatNamesMain() throws {
        let (core, events) = makeEventCore()
        try numberRightToLeft(core)
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        emit(core)
        #expect(data(in: events())?["screen"] == .number(2))
        #expect(data(in: events())?["main"] == .bool(true))
    }

    /// A display arriving on a fullscreen space emits NOTHING —
    /// the pre-#888 silence (review, 2026-08-18).
    ///
    /// The fallback used to substitute the MAIN display's Desktop
    /// here while `monitor` still named the switched one, so the
    /// event described a switch that never happened: e.g.
    /// `desktop: 1, monitor: 2`.
    @Test("A fullscreen arrival emits nothing, never a mixed pair")
    func fullscreenArrivalIsSilent() {
        let (core, events) = makeEventCore()
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(10, display: "UUID-A", current: true),
            authoritySpace(11, display: "UUID-A"),
            authoritySpace(20, display: "UUID-B"),
            authoritySpace(
                98,
                display: "UUID-B",
                current: true,
                isUser: false
            ),
        ]
        // KiwiHub's open overview still learns of it (#4233).
        var reads = 0
        core.onDesktopsRead = { reads += 1 }
        emit(core)
        #expect(data(in: events()) == nil)
        #expect(reads == 1)
    }

    /// The overview re-reads the arrivals, so its hook waits for
    /// the switch's own reads, as the event does (#4233).
    @Test("The re-read hook waits for the switch's reads")
    func readHookWaitsForTheFold() {
        let (core, events) = makeEventCore()
        var eventsAtRead: [Int] = []
        core.onDesktopsRead = {
            eventsAtRead.append(
                events().filter { $0.0 == .desktopChange }.count
            )
        }
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 21
        )
        core.eventLoop.beginSwitchReconcile()
        emit(core)
        #expect(eventsAtRead.isEmpty, "ran ahead of the reads")
        let owed = core.eventLoop.switchReads.afterFold
        core.eventLoop.switchReads.drop()
        owed.forEach { $0() }
        #expect(eventsAtRead == [1])
    }
}
