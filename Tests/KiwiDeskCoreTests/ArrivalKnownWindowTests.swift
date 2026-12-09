import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A window id WindowServer already created is never held for
/// `lateCreateBound` (#2867): WindowServer reports one create per
/// id, at its first order-in, so an app re-showing a window it
/// only hid gets none. A close return reads new at once; any other
/// id the ledger saw before its bound reads existing at once.
@Suite("An already-seen window settles at once (#2867)", .serialized)
@MainActor
struct ArrivalKnownWindowTests {
    private typealias Events = [(KiwiNotification, JSONValue)]
    private let mine = WindowID(4)

    // MARK: - The door

    private func door(live: Bool = true) -> ArrivalProvenanceDoor {
        let door = ArrivalProvenanceDoor()
        door.ledger.isLive = live
        return door
    }

    private func read(
        _ door: ArrivalProvenanceDoor,
        bootStep: Bool = false,
        closeReturn: Bool = false,
        at now: Date
    ) -> ArrivalProvenance {
        door.provenance(
            of: mine,
            bootStep: bootStep,
            own: false,
            closeReturn: closeReturn,
            now: now
        )
    }

    @Test("a close return reads new on every host, never held")
    func closeReturnArm() {
        let now = Date()
        for live in [true, false] {
            let got = read(door(live: live), closeReturn: true, at: now)
            #expect(got == .closeReturn)
        }
        #expect(ArrivalProvenance.closeReturn.isNew == true)
        #expect(ArrivalProvenance.closeReturn.watchedOpen)
        // A boot step's adoption stays existing.
        #expect(
            read(door(), bootStep: true, closeReturn: true, at: now)
                == .existing
        )
    }

    @Test("an id created before the ledger's bound reads existing")
    func createdBeforeBoundArm() {
        let door = door()
        let created = Date()
        door.ledger.noteCreated(mine, at: created)
        #expect(read(door, at: created) == .created)
        let later = created.addingTimeInterval(WindowCreateLedger.bound)
        #expect(read(door, at: later) == .existing)
        // Remembered past other windows' creates.
        door.ledger.noteCreated(WindowID(5), at: later)
        #expect(read(door, at: later.addingTimeInterval(600)) == .existing)
    }

    @Test("an unseen or destroyed id still waits for its create")
    func unseenIdStillWaits() {
        let door = door()
        let created = Date()
        #expect(read(door, at: created) == .awaitingCreate)
        door.ledger.noteCreated(mine, at: created)
        door.ledger.noteDestroyed(mine)
        let later = created.addingTimeInterval(WindowCreateLedger.bound)
        #expect(read(door, at: later) == .awaitingCreate)
    }

    @Test("a route's stop forgets its creates")
    func stopForgetsCreates() {
        let door = door()
        let created = Date()
        door.ledger.noteCreated(mine, at: created)
        door.ledger.isLive = false
        door.ledger.isLive = true
        let later = created.addingTimeInterval(WindowCreateLedger.bound)
        #expect(read(door, at: later) == .awaitingCreate)
    }

    /// The close mark is handed in (#2867): any new stored
    /// property, whatever its name or type, is a store the door
    /// keeps beside the fold's and owes a ruling.
    @Test("the door stores nothing beyond its known state")
    func doorStoresNoClosedSet() {
        let labels = Mirror(reflecting: ArrivalProvenanceDoor())
            .children.compactMap(\.label)
        #expect(
            Set(labels) == ["ledger", "waiting", "landed", "pocketClaims"],
            "found: \(labels)"
        )
    }

    // MARK: - The wiring

    private func makeCore() -> (KiwiCore, () -> Events, () -> [String]) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwidesk-known-arrival-\(UUID().uuidString)"
                )
        )
        core.windowCreates.isLive = true
        var events: Events = []
        var lines: [String] = []
        core.bus.addSink { events.append(($0, $1)) }
        core.onLog = { lines.append($0) }
        return (core, { events }, { lines })
    }

    private func window(_ id: WindowID) -> ManagedWindow {
        ManagedWindow(
            id: id,
            pid: 900_007,
            appName: "App",
            appBundleID: "app.test",
            frame: CGRect(x: 100, y: 100, width: 600, height: 400)
        )
    }

    private func reasons(_ events: Events) -> [JSONValue?] {
        events.filter { $0.0 == .windowCreated }.map {
            guard case .object(let payload) = $0.1 else { return nil }
            return payload["reason"]
        }
    }

    /// Advances `core`'s clock past the held arrival's bound and
    /// settles it.
    private func expire(_ core: KiwiCore) {
        let now = core.wallClock().addingTimeInterval(
            LaunchFollowIntent.lateCreateBound
        )
        core.wallClock = { now }
        core.resolveExpiredArrivals()
    }

    @Test("a hidden-on-close window shown again is new at once")
    func closeReturnIsNewAtOnce() {
        let (core, events, lines) = makeCore()
        // Open before KiwiDesk watched: no create ever comes.
        core.eventLoop.onEvent(.windowCreated(window(mine)))
        expire(core)
        core.eventLoop.onEvent(
            .windowDestroyed(mine, wasMinimized: false)
        )
        #expect(core.state.closedDepartures.contains(mine))
        let timeouts = lines().count
        core.eventLoop.onEvent(.windowCreated(window(mine)))
        #expect(
            reasons(events()) == [.string("existing"), .string("new")]
        )
        #expect(core.arrivals.waiting.isEmpty)
        #expect(core.deferred.task(for: .arrivalBound) == nil)
        #expect(
            !lines().dropFirst(timeouts).contains {
                $0.contains("no WindowServer create")
            }
        )
    }

    @Test("a window created before the bound re-adopted is existing")
    func knownIdIsExistingAtOnce() {
        let (core, events, lines) = makeCore()
        core.windowServerChanged(.created, id: mine)
        let later = core.wallClock().addingTimeInterval(
            WindowCreateLedger.bound
        )
        core.wallClock = { later }
        core.eventLoop.onEvent(.windowCreated(window(mine)))
        #expect(reasons(events()) == [.string("existing")])
        #expect(core.arrivals.waiting.isEmpty)
        #expect(!lines().contains { $0.contains("no WindowServer") })
    }

    /// A close empties the slot and marks the window closed, so the
    /// return never carries `returnedToPocket` into the reason,
    /// where `returned` would beat `new`, and reads new past the
    /// ledger's bound.
    @Test("a pocket window closed and shown again is new")
    func pocketCloseReturnIsNew() {
        let (core, events, _) = makeCore()
        core.windowServerChanged(.created, id: mine)
        core.eventLoop.onEvent(.windowCreated(window(mine)))
        core.state.apply(.windowFocused(mine))
        core.execute("pocket")
        #expect(core.state.pocketPhase(of: mine) == .pocketed)
        core.eventLoop.onEvent(
            .windowDestroyed(mine, wasMinimized: false)
        )
        #expect(core.state.pocketPhase(of: mine) == nil)
        #expect(core.state.closedDepartures.contains(mine))
        let later = core.wallClock().addingTimeInterval(
            WindowCreateLedger.bound
        )
        core.wallClock = { later }
        core.eventLoop.onEvent(.windowCreated(window(mine)))
        #expect(reasons(events()) == [.string("new"), .string("new")])
        #expect(core.arrivals.waiting.isEmpty)
    }

    @Test("a Pocket key's claim takes a close return at once")
    func pocketClaimTakesACloseReturn() {
        let fixture = PocketAppFixture()
        let core = fixture.core
        core.windowCreates.isLive = true
        fixture.arrive(9)
        expire(core)
        core.eventLoop.onEvent(
            .windowDestroyed(WindowID(9), wasMinimized: false)
        )
        #expect(core.state.closedDepartures.contains(WindowID(9)))
        fixture.press()
        fixture.arrive(9)
        #expect(fixture.owner(of: WindowID(9)) == PocketAppFixture.app)
        #expect(core.arrivals.waiting.isEmpty)
    }
}
