import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Load that can't read or write its own profile changes nothing;
/// one that lands though another profile kept the screens is a Load
/// (#4089).
@Suite("A profile load that fails on disk (#4089)", .serialized)
@MainActor
struct ProfileLoadFailureTests {
    private static let monitors = ["A:100x100", "B:100x100"]

    /// "Other" holds the connected pair and is live; "Target" knows
    /// two screens, but not these.
    private func makeSeeded() throws -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        for (index, name) in ["A", "B"].enumerated() {
            core.state.workspaces.upsertDisplay(
                Display(
                    id: DisplayID(UInt32(index + 1)),
                    name: name,
                    frame: CGRect(
                        x: CGFloat(index) * 100,
                        y: 0,
                        width: 100,
                        height: 100
                    )
                )
            )
        }
        for (name, set) in [
            ("Target", ["C:100x100", "D:100x100"]),
            ("Other", Self.monitors),
        ] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: set)],
                    spaces: ["1", "2"],
                    spaceModes: ["1": .bsp, "2": .bsp],
                    settings: TilingSettings()
                )
            )
        }
        core.loadConfig()
        try #require(core.profiles.currentName == "Other")
        return core
    }

    private func lock(
        _ name: String,
        in core: KiwiCore,
        _ locked: Bool
    ) throws {
        try FileManager.default.setAttributes(
            [.immutable: locked],
            ofItemAtPath: core.profiles.fileURL(name: name).path
        )
    }

    @Test("a holder that takes no write leaves the load landed")
    func lockedHolderStillLoads() throws {
        let core = try makeSeeded()
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        let thrown = #expect(throws: ProfileClaimFailed.self) {
            try core.loadProfile(named: "Target")
        }

        #expect(thrown?.claimant == "Target")
        #expect(thrown?.holder == "Other")
        #expect(core.profiles.currentName == "Target")
        #expect(!core.profiles.isDirty)
        #expect(core.profiles.lastProfile(count: 2)?.name == "Target")
    }

    /// The profile's own half of a failed load.
    nonisolated enum Break: CaseIterable { case unreadable, unwritable }

    @Test(
        "a load of a profile it can't store changes nothing",
        arguments: Break.allCases
    )
    func ownFailureChangesNothing(_ how: Break) throws {
        let core = try makeSeeded()
        let order = ScreenOrder(["B:100x100", "A:100x100"])
        core.profiles.setSessionScreenOrder(order, for: "Other")
        core.setSessionArrangement(
            ["2": ScreenSlotKey(count: 2, number: 1)!],
            for: "Other"
        )
        let arrangement = core.profiles.sessionArrangement
        switch how {
        case .unreadable:
            try Data("{".utf8).write(
                to: core.profiles.fileURL(name: "Target")
            )
        case .unwritable:
            try lock("Target", in: core, true)
        }
        defer { try? lock("Target", in: core, false) }

        #expect {
            try core.loadProfile(named: "Target")
        } throws: {
            !($0 is ProfileClaimFailed)
        }

        #expect(core.profiles.currentName == "Other")
        #expect(core.sessionScreenOrder == order)
        #expect(arrangement != nil)
        #expect(core.profiles.sessionArrangement == arrangement)
    }

    @Test(
        "Use still makes the default, whether or not it has to load",
        arguments: [true, false]
    )
    func useStillSetsTheDefault(inPlace: Bool) throws {
        let core = try makeSeeded()
        // Screen 2 of the order Use stores below is "A".
        var target = try core.profiles.read(name: "Target")
        target.pin("2", to: ScreenSlotKey(count: 2, number: 2)!)
        try core.profiles.write(target)
        if inPlace { try runTargetInPlace(core) }
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        #expect(throws: ProfileClaimFailed.self) {
            try core.useForNewScreens(
                named: "Target",
                order: ScreenOrder(Self.monitors.reversed()),
                alwaysUse: true
            )
        }

        #expect(core.profiles.currentName == "Target")
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Target")
        #expect(core.profiles.lastProfile(count: 2)?.name == "Target")
        #expect(core.spacePins["2"] == "A:100x100")
        #expect(!core.profiles.isDirty)
    }

    /// Live on screens "Other" holds, as a Desktop binding leaves it.
    private func runTargetInPlace(_ core: KiwiCore) throws {
        core.apply(
            profile: try core.profiles.read(name: "Target"),
            cause: .event
        )
        core.profiles.markDirty()
        try #require(core.profiles.currentName == "Target")
    }

    @Test("a pick that can't store its profile keeps the renumber")
    func pickOwnFailureKeepsTheRenumber() throws {
        let core = try makeSeeded()
        let order = ScreenOrder(["B:100x100", "A:100x100"])
        core.profiles.setSessionScreenOrder(order, for: "Other")
        try lock("Target", in: core, true)
        defer { try? lock("Target", in: core, false) }

        #expect {
            try core.claimMonitorSet(Self.monitors, for: "Target")
        } throws: {
            !($0 is ProfileClaimFailed)
        }

        #expect(core.sessionScreenOrder == order)
    }

    @Test("New Profile… still takes the window's order and default")
    func newProfileFinishes() throws {
        let core = try makeSeeded()
        let order = ScreenOrder(Self.monitors.reversed())
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        #expect(throws: ProfileClaimFailed.self) {
            try core.newProfileForNewScreens(
                named: "Fresh",
                order: order,
                alwaysUse: true
            )
        }

        #expect(core.profiles.currentName == "Fresh")
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Fresh")
        let fresh = try core.profiles.read(name: "Fresh")
        #expect(
            fresh.set(matching: Self.monitors)?.monitors
                == order.fingerprints
        )
    }

    @Test("the commands say the act landed")
    func commandsSayItLanded() throws {
        let core = try makeSeeded()
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        let load = core.execute("load_profile", args: [.string("Target")])
        let save = core.execute("save_profile", args: [.string("Fresh")])

        #expect(load.error?.hasPrefix("loaded: 'Target' is stored") == true)
        #expect(save.error?.hasPrefix("saved: 'Fresh' is stored") == true)
    }

    @Test("the tour's Continue onto the starter still finishes")
    func tourStillStarts() throws {
        let core = try makeSeeded()
        var starter = try core.profiles.read(name: "Target")
        starter.isStarterSetup = true
        try core.profiles.write(starter)
        let layout = StarterSetup.standardLayout(
            displays: core.state.workspaces.allDisplays,
            mainID: nil
        )
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        try core.startTour(with: layout, replacing: nil)

        #expect(core.profiles.currentName == "Target")
        #expect(logs.contains { $0.hasPrefix("tour:") })
    }

    @Test("the tour's Continue onto a preset keeps its copy")
    func tourPresetStillStarts() throws {
        let core = try makeSeeded()
        let layout = try #require(
            StandardProfiles.workflows.first { $0.screenCount == 2 }
        )
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        let copy = try core.startTour(with: layout, replacing: nil)

        #expect(copy?.profile.name == layout.name)
        #expect(core.profiles.currentName == layout.name)
    }

    @Test("a refused delete leaves the profile live and stored")
    func refusedDelete() throws {
        let core = try makeSeeded()
        try lock("Other", in: core, true)
        defer { try? lock("Other", in: core, false) }

        #expect(throws: (any Error).self) {
            try core.deleteProfile(named: "Other")
        }

        #expect(core.profiles.currentName == "Other")
        #expect(core.profiles.list().contains("Other"))
        try lock("Other", in: core, false)
        try core.deleteProfile(named: "Other")
        #expect(!core.profiles.list().contains("Other"))
        #expect(core.profiles.currentName != "Other")
    }
}
