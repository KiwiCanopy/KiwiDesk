import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The New Screen Setup window moves Spaces only the first time a
/// profile meets a screen count (#3644 ▸ ruling 2026-12-03): at a
/// count it knows, Use and Later renumber and move nothing, while
/// Copy… places its copy's Spaces freely.
@Suite("New Screen Setup on a known count (#3644)", .serialized)
@MainActor
struct NewScreenSetupKnownCountTests {
    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 1920, y: 0, width: 1440, height: 900)
    )
    private let lg = Display(
        id: DisplayID(2),
        name: "LG",
        frame: CGRect(x: 3360, y: 0, width: 2560, height: 1440)
    )
    private let dell = Display(
        id: DisplayID(3),
        name: "DELL",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )
    private static let first = ScreenSlotKey(count: 2, number: 1)!
    private static let second = ScreenSlotKey(count: 2, number: 2)!

    /// "Desk" holds laptop + LG with its first Space on Screen 1 and
    /// its second on Screen 2; Dell + laptop are connected now, a
    /// setup nobody holds at a count Desk knows.
    private func deskOnNewPair() throws -> (KiwiCore, [SpaceID]) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-known-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([laptop, lg]))
        core.execute("save_profile", args: [.string("Desk")])
        var desk = try core.profiles.read(name: "Desk")
        desk.upsert(
            MonitorSet(monitors: [laptop.fingerprint, lg.fingerprint]),
            reordering: true
        )
        let spaces = desk.orderedSpaces
        try #require(spaces.count >= 2)
        desk.replacePins(
            with: ScreenPins([
                spaces[0]: Self.first,
                spaces[1]: Self.second,
            ])
        )
        try core.profiles.write(desk)
        core.execute("load_profile", args: [.string("Desk")])
        core.handle(.displaysChanged([laptop]))
        core.handle(.displaysChanged([dell, laptop]))
        return (core, Array(spaces.prefix(2)))
    }

    private func view(_ core: KiwiCore, _ name: String) throws
        -> [SpaceID: ScreenSlotKey]
    {
        try core.profiles.read(name: name).spaceMonitorMap.view(count: 2)
    }

    @Test("the door answers whether the count is stored")
    func doorReadsTheCount() throws {
        let (core, _) = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        #expect(core.newScreenSetupStoresArrangement(for: "Desk", in: order))
        #expect(!core.newScreenSetupStoresArrangement(for: nil, in: order))
    }

    @Test("Use refuses a moved Space and writes nothing")
    func useRefusesAMove() throws {
        let (core, spaces) = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        let before = try core.profiles.read(name: "Desk")
        #expect(throws: NewScreenSetupRefusal.arrangementStored) {
            try core.useForNewScreens(
                named: "Desk",
                order: order,
                arrangement: [
                    spaces[0]: Self.second,
                    spaces[1]: Self.second,
                ],
                alwaysUse: false
            )
        }
        #expect(try core.profiles.read(name: "Desk") == before)
    }

    @Test("a refused Copy writes no profile")
    func refusedCopyWritesNothing() throws {
        let (core, _) = try deskOnNewPair()
        let before = core.profiles.list()
        #expect(throws: NewScreenSetupRefusal.arrangementInvalid) {
            try core.copyForNewScreens(
                of: "Desk",
                named: "Desk copy",
                order: core.newScreenSetupOrder(for: "Desk"),
                arrangement: [SpaceID("Ghost"): Self.second],
                alwaysUse: false
            )
        }
        #expect(core.profiles.list() == before)
    }

    @Test("Use renumbers the screens and keeps the stored pins")
    func useRenumbers() throws {
        let (core, spaces) = try deskOnNewPair()
        let opened = core.newScreenSetupOrder(for: "Desk")
        let swapped = ScreenOrder(opened.fingerprints.reversed())
        try core.useForNewScreens(
            named: "Desk",
            order: swapped,
            alwaysUse: false
        )
        let desk = try core.profiles.read(name: "Desk")
        #expect(
            desk.set(matching: [dell.fingerprint, laptop.fingerprint])?
                .monitors == swapped.fingerprints
        )
        #expect(try view(core, "Desk")[spaces[0]] == Self.first)
        #expect(try view(core, "Desk")[spaces[1]] == Self.second)
    }

    @Test("Use admits the arrangement the window shows, Later's")
    func useAdmitsTheShownSession() throws {
        let (core, spaces) = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        let stored = try view(core, "Desk")
        let session = [spaces[0]: Self.second, spaces[1]: Self.second]
        core.setSessionArrangement(session, for: "Desk")
        #expect(
            core.newScreenSetupArrangement(for: "Desk", in: order)
                == session
        )
        #expect(throws: NewScreenSetupRefusal.arrangementStored) {
            try core.useForNewScreens(
                named: "Desk",
                order: order,
                arrangement: stored,
                alwaysUse: false
            )
        }
        try core.useForNewScreens(
            named: "Desk",
            order: order,
            alwaysUse: false
        )
        #expect(try view(core, "Desk")[spaces[0]] == Self.second)
    }

    /// Later ran, then the profile's file lost one of its Spaces.
    @Test("Use still stores Later's arrangement without a lost Space")
    func useDropsALostSpace() throws {
        let (core, spaces) = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        core.setSessionArrangement(
            [spaces[0]: Self.second, spaces[1]: Self.second],
            for: "Desk"
        )
        var desk = try core.profiles.read(name: "Desk")
        desk.unpinAll(spaces[1])
        desk.spaces.removeAll { $0 == spaces[1] }
        desk.spaceModes[spaces[1]] = nil
        try core.profiles.write(desk)

        try core.useForNewScreens(
            named: "Desk",
            order: order,
            alwaysUse: false
        )

        let stored = try view(core, "Desk")
        #expect(stored[spaces[0]] == Self.second)
        #expect(stored[spaces[1]] == nil)
    }

    @Test("Later refuses a moved Space")
    func laterRefusesAMove() throws {
        let (core, spaces) = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        #expect(throws: NewScreenSetupRefusal.arrangementStored) {
            try core.laterForNewScreens(
                named: "Desk",
                order: order,
                arrangement: [spaces[0]: Self.second]
            )
        }
    }

    @Test("Copy stores its own arrangement and leaves the source alone")
    func copyPlacesItsSpaces() throws {
        let (core, spaces) = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        let moved = [spaces[0]: Self.second, spaces[1]: Self.second]
        let name = try core.copyForNewScreens(
            of: "Desk",
            named: "Desk Copy",
            order: order,
            arrangement: moved,
            alwaysUse: false
        )
        #expect(try view(core, name)[spaces[0]] == Self.second)
        #expect(try view(core, "Desk")[spaces[0]] == Self.first)
    }

    @Test("Use on a count the profile does not know stores its edits")
    func firstUseStoresEdits() throws {
        let (core, spaces) = try deskOnNewPair()
        core.handle(.displaysChanged([dell]))
        let order = core.newScreenSetupOrder(for: "Desk")
        #expect(!core.newScreenSetupStoresArrangement(for: "Desk", in: order))
        let one = ScreenSlotKey(count: 1, number: 1)!
        try core.useForNewScreens(
            named: "Desk",
            order: order,
            arrangement: [spaces[0]: one],
            alwaysUse: false
        )
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.spaceMonitorMap.view(count: 1)[spaces[0]] == one)
        #expect(desk.spaceMonitorMap.view(count: 1)[spaces[1]] == nil)
    }
}
