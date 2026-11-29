import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The New Screen Setup window's Core doors (#3648): Use stores the
/// numbers the window showed and claims the setup; Copy… and New
/// Profile… make a profile and Use it; the picture's query reads the
/// picked profile's own numbers; the Screens page row sets or clears
/// this Mac's default.
@Suite("New Screen Setup doors (#3648)", .serialized)
@MainActor
struct NewScreenSetupDoorTests {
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
    /// Joins on the LEFT, standing in for the LG.
    private let dell = Display(
        id: DisplayID(3),
        name: "DELL",
        frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
    )

    /// "Desk" holds laptop + LG (laptop Screen 1); Dell + laptop now
    /// connected, nobody holding them.
    private func deskOnNewPair() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3648-door-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([laptop, lg]))
        core.execute("save_profile", args: [.string("Desk")])
        var desk = try core.profiles.read(name: "Desk")
        desk.upsert(
            MonitorSet(monitors: [laptop.fingerprint, lg.fingerprint]),
            reordering: true
        )
        try core.profiles.write(desk)
        core.handle(.displaysChanged([laptop]))
        core.handle(.displaysChanged([dell, laptop]))
        #expect(core.profiles.currentName == "Desk")
        return core
    }

    @Test(
        "a known screen keeps its number, the newcomer takes the free one"
    )
    func pictureKeepsKnownNumbers() throws {
        let core = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: "Desk")
        #expect(order.fingerprints == [laptop.fingerprint, dell.fingerprint])
        let screens = core.newScreenSetupScreens(for: "Desk", in: order)
        #expect(screens.map(\.number) == [1, 2])
        #expect(screens.map(\.keeps) == [true, false])
        #expect(screens.map(\.display.id) == [laptop.id, dell.id])
    }

    @Test("the Standard's picture numbers left to right and keeps nothing")
    func standardPicture() throws {
        let core = try deskOnNewPair()
        let order = core.newScreenSetupOrder(for: nil)
        #expect(order.fingerprints == [dell.fingerprint, laptop.fingerprint])
        let screens = core.newScreenSetupScreens(for: nil, in: order)
        #expect(screens.allSatisfy { !$0.keeps })
        #expect(screens.allSatisfy { !$0.spaces.isEmpty })
    }

    @Test("Use stores the shown numbers, records last used, claims")
    func useStoresTheOrder() throws {
        let core = try deskOnNewPair()
        let swapped = ScreenOrder([dell.fingerprint, laptop.fingerprint])
        try core.useForNewScreens(
            named: "Desk",
            order: swapped,
            alwaysUse: false
        )
        let desk = try core.profiles.read(name: "Desk")
        #expect(
            desk.set(matching: core.liveFingerprints)?.monitors
                == swapped.fingerprints
        )
        #expect(core.profiles.lastProfile(count: 2)?.name == "Desk")
        #expect(core.profiles.defaultProfile(count: 2) == nil)
        #expect(!core.profiles.isDirty)
        #expect(core.liveScreenOrder == swapped)
    }

    @Test("Use with Always use makes it this Mac's default")
    func alwaysUseSetsTheDefault() throws {
        let core = try deskOnNewPair()
        try core.useForNewScreens(
            named: "Desk",
            order: core.newScreenSetupOrder(for: "Desk"),
            alwaysUse: true
        )
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Desk")
    }

    @Test("Use takes the setup from its holder")
    func useClaims() throws {
        let core = try deskOnNewPair()
        core.execute("save_profile", args: [.string("Couch")])
        let released = try core.useForNewScreens(
            named: "Desk",
            order: core.newScreenSetupOrder(for: "Desk"),
            alwaysUse: false
        )
        #expect(released == ["Couch"])
        let couch = try core.profiles.read(name: "Couch")
        #expect(couch.set(matching: core.liveFingerprints) == nil)
    }

    @Test("Use refuses an order that is not these screens")
    func useRefusesAForeignOrder() throws {
        let core = try deskOnNewPair()
        #expect(throws: (any Error).self) {
            try core.useForNewScreens(
                named: "Desk",
                order: ScreenOrder([lg.fingerprint, laptop.fingerprint]),
                alwaysUse: false
            )
        }
    }

    @Test("Copy… makes a new profile on these screens and leaves Desk")
    func copyLeavesTheSource() throws {
        let core = try deskOnNewPair()
        let name = try core.copyForNewScreens(
            of: "Desk",
            named: "Desk at home",
            order: core.newScreenSetupOrder(for: "Desk"),
            alwaysUse: true
        )
        #expect(name == "Desk at home")
        let copy = try core.profiles.read(name: name)
        #expect(copy.set(matching: core.liveFingerprints) != nil)
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.set(matching: core.liveFingerprints) == nil)
        #expect(core.profiles.currentName == name)
        #expect(core.profiles.defaultProfile(count: 2)?.name == name)
    }

    @Test("New Profile… makes a Standard profile on these screens")
    func newFromStandard() throws {
        let core = try deskOnNewPair()
        let name = try core.newProfileForNewScreens(
            named: "Fresh",
            order: core.newScreenSetupOrder(for: nil),
            alwaysUse: false
        )
        let fresh = try core.profiles.read(name: name)
        #expect(fresh.set(matching: core.liveFingerprints) != nil)
        #expect(core.profiles.currentName == name)
        #expect(core.profiles.lastProfile(count: 2)?.name == name)
    }

    @Test("the Screens row sets and clears this Mac's default")
    func screensRowDefault() throws {
        let core = try deskOnNewPair()
        try core.setDefaultProfile("Desk", count: 2)
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Desk")
        try core.setDefaultProfile(nil, count: 2)
        #expect(core.profiles.defaultProfile(count: 2) == nil)
        #expect(throws: (any Error).self) {
            try core.setDefaultProfile("Desk", count: 1)
        }
    }
}
