import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A `T` name across an unplug, a profile switch and a restart
/// (#4530): a wrong rename would merge two Spaces' windows.
@Suite("Temporary Space names (#4530)", .serialized)
@MainActor
struct TemporarySpaceNameTests {
    private let desk = HeldSpaceDesk()

    private func order(_ core: KiwiCore) -> [String] {
        core.state.workspaces.allSpaces.map(\.id.raw)
    }

    private func windows(_ core: KiwiCore, _ space: SpaceID) -> [WindowID] {
        core.state.workspaces[space]?.windows ?? []
    }

    private func file(_ window: Int, _ space: SpaceID, in core: KiwiCore) {
        core.state.windows.upsert(desk.window(window))
        core.state.workspaces.add(WindowID(UInt32(window)), to: space)
    }

    /// T1 on the DELL behind 3, with window 30 in it.
    private func withT1() throws -> KiwiCore {
        let core = try desk.docked()
        try #require(core.makeSpace(beside: "3") == "T1")
        file(30, "T1", in: core)
        return core
    }

    /// A profile for both screens that has a T1 of its own.
    private func own() -> Profile {
        desk.profile(
            "own",
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: ["1", "T1", "mail"]
        )
    }

    /// One that has no T1 at all.
    private func other() -> Profile {
        desk.profile(
            "other",
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: ["1", "2"]
        )
    }

    private func boot(from a: KiwiCore, profile: String) throws -> KiwiCore {
        let session = try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONEncoder().encode(a.sessionSnapshot())
        )
        let core = makeTestCore(configDirectory: a.configDirectory)
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        core.execute("load_profile", args: [.string(profile)])
        for window in [30, 31] { file(window, "1", in: core) }
        core.arrangeBootDesk(session: session)
        return core
    }

    /// Windows 30 and 31 each in a Space of their own.
    private func expectApart(_ core: KiwiCore, _ note: Comment) {
        let first = core.state.workspaces.space(of: WindowID(30))
        let second = core.state.workspaces.space(of: WindowID(31))
        #expect(first != nil && second != nil && first != second, note)
    }

    @Test("Unplugged it keeps its name, and comes back temporary")
    func heldKeepsItsName() throws {
        let core = try withT1()
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.state.heldSpaces["T1"]?.name == "T1")
        #expect(!core.isTemporary("T1"))
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        #expect(core.state.heldSpaces["T1"] == nil)
        #expect(core.isTemporary("T1"))
        #expect(core.state.workspaces.display(of: "T1") == desk.dell.id)
        #expect(windows(core, "T1") == [WindowID(30)])
    }

    @Test("Into a profile with its own T1 it moves, and never merges")
    func intoAnOwnT1AndBack() throws {
        let core = try withT1()
        try core.profiles.write(own())
        core.execute("load_profile", args: [.string("own")])
        #expect(core.state.heldSpaces["T1"] == nil)
        #expect(core.state.heldSpaces["T2"]?.isTemporary == true)
        #expect(windows(core, "T2") == [WindowID(30)])
        #expect(windows(core, "T1").isEmpty)
        #expect(!core.isTemporary("T1"))
        file(31, "T1", in: core)
        core.execute("load_profile", args: [.string("desk")])
        // Back temporary under the name it holds; the profile's own
        // T1 is held in turn.
        #expect(core.isTemporary("T2"))
        #expect(windows(core, "T2") == [WindowID(30)])
        #expect(core.state.heldSpaces["T1"]?.name == "T1")
        #expect(windows(core, "T1") == [WindowID(31)])
        core.execute("load_profile", args: [.string("own")])
        #expect(windows(core, "T1") == [WindowID(31)])
        expectApart(core, "a second switch")
    }

    @Test("The same holds across a restart", arguments: ["own", "desk"])
    func acrossARestart(profile: String) throws {
        let core = try withT1()
        try core.profiles.write(own())
        core.execute("load_profile", args: [.string("own")])
        file(31, "T1", in: core)
        let b = try boot(from: core, profile: profile)
        #expect(windows(b, "T2") == [WindowID(30)])
        expectApart(b, "booted into \(profile)")
        b.execute("load_profile", args: [.string("desk")])
        #expect(windows(b, "T2") == [WindowID(30)])
        #expect(b.isTemporary("T2"))
        expectApart(b, "then into desk")
    }

    @Test("Shown at the switch, its windows stay in front")
    func shownItStaysShown() throws {
        let core = try withT1()
        try core.profiles.write(own())
        core.state.workspaces.activate("T1")
        core.state.workspaces.focus(WindowID(30), in: "T1")
        core.execute("load_profile", args: [.string("own")])
        #expect(core.state.workspaces.activeSpace == "T2")
    }

    /// Its app hidden, the Space has no member and no away one, and
    /// the switch ends it, straight into the namesake or by way of a
    /// profile without one.
    @Test(
        "A hidden app's window returns to no namesake",
        arguments: [["own"], ["other", "own"]]
    )
    func hiddenWindowStaysApart(route: [String]) throws {
        let core = try withT1()
        try core.profiles.write(own())
        try core.profiles.write(other())
        core.handle(.windowHidden(WindowID(30)))
        try #require(
            core.state.rememberedSpaces[WindowID(30)] == .departed("T1")
        )
        core.state.restoredFrames[WindowID(30)] = .init(
            frame: CGRect(x: 9, y: 9, width: 300, height: 200)
        )
        for name in route {
            core.execute("load_profile", args: [.string(name)])
        }
        #expect(core.state.heldSpaces["T1"] == nil)
        #expect(core.state.heldSpaces["T2"] == nil)
        #expect(core.state.restoredFrames[WindowID(30)] == nil)
        core.handle(.windowCreated(desk.window(30)))
        #expect(windows(core, "T1").isEmpty)
    }

    /// Its place names T1 as `desk`'s, which `own`'s T1 is not.
    @Test("A pocketed window's place follows the Space, not the name")
    func pocketedPlaceFollows() throws {
        let core = try withT1()
        file(31, "T1", in: core)
        try core.profiles.write(own())
        core.state.workspaces.activate("T1")
        core.state.workspaces.focus(WindowID(31), in: "T1")
        try #require(core.execute("pocket").isSuccess)
        try #require(core.state.pocket.first?.place?.space == "T1")
        core.execute("load_profile", args: [.string("own")])
        #expect(core.state.pocket.first?.place?.space == "T2")
        #expect(windows(core, "T1").isEmpty)
    }

    /// Something loaded `own` while the screen was locked.
    @Test("An unlock files nothing into the namesake")
    func unlockStaysApart() throws {
        let core = try withT1()
        try core.profiles.write(own())
        let locked = core.sessionSnapshot()
        core.execute("load_profile", args: [.string("own")])
        core.restoreAndSettleAfterWake(locked)
        #expect(windows(core, "T1").isEmpty)
        #expect(windows(core, "T2") == [WindowID(30)])
    }

    /// Both profiles have 1 and 2, filed differently (#4613).
    @Test("An unlock replays nothing into another profile's Spaces")
    func unlockUnderAnotherProfile() throws {
        let core = try desk.docked()
        try core.profiles.write(other())
        file(31, "2", in: core)
        core.state.workspaces.activate("2")
        let locked = core.sessionSnapshot()
        core.execute("load_profile", args: [.string("other")])
        file(31, "1", in: core)
        file(13, "2", in: core)
        core.state.workspaces.activate("1")
        #expect(!core.restoreAndSettleAfterWake(locked))
        #expect(windows(core, "1").contains(WindowID(31)))
        #expect(windows(core, "2") == [WindowID(13)])
        #expect(core.state.workspaces.activeSpace == "1")
    }

    enum Rename: CaseIterable { case none, locked, replayOwed }

    /// The control, and a rename before the replay is no other profile.
    @Test("Under its own profile it replays", arguments: Rename.allCases)
    func unlockUnderItsOwn(rename: Rename) async throws {
        let core = try desk.docked()
        file(31, "2", in: core)
        let wake = core.sleepWake
        wake.restoreDelayMS = 0
        wake.captureState = { [weak core] in core?.sessionSnapshot() }
        wake.restoreState = { [weak core] in
            core?.restoreAndSettleAfterWake($0) ?? false
        }
        wake.systemWillRest(.direct)
        file(31, "1", in: core)
        if rename == .locked {
            try core.renameProfile(from: "desk", to: "office")
        }
        wake.systemDidReturn(.direct)
        if rename == .replayOwed {
            try core.renameProfile(from: "desk", to: "office")
        }
        await wake.pendingReplay?.value
        #expect(windows(core, "2") == [WindowID(31)])
    }

    /// After a logout windows come back late, under new ids.
    @Test("A login matches no late window to the namesake")
    func loginStaysApart() throws {
        let a = try withT1()
        try a.profiles.write(own())
        for (id, space) in [(UInt32(30), "T1"), (31, "1")] {
            var window = desk.window(Int(id))
            window.appBundleID = "app.\(id)"
            window.title = "w\(id)"
            a.state.windows.upsert(window)
            a.state.workspaces.add(WindowID(id), to: SpaceID(space))
        }
        var frozen = a.sessionSnapshot()
        frozen.frozenForLogout = true
        let b = makeTestCore(configDirectory: a.configDirectory)
        b.handle(.displaysChanged([desk.builtIn, desk.dell]))
        b.execute("load_profile", args: [.string("own")])
        b.crash.bootTime = { frozen.capturedAt.addingTimeInterval(1) }
        b.crash.captureState = { frozen }
        b.crash.autosave()
        b.arrangeBootDesk(session: b.crash.takeBootSnapshot())
        // The control: the match is open, for the Space both have.
        #expect(b.state.crossSession.pending.map(\.space) == ["1"])
        var late = desk.window(40)
        late.appBundleID = "app.30"
        late.title = "w30"
        b.handle(.windowCreated(late))
        #expect(windows(b, "T1").isEmpty)
    }

    /// No switch ran: KiwiDesk quit in `desk` and came up in `own`.
    @Test("A restart straight into a profile with its own T1")
    func bootIntoAnother() throws {
        let core = try withT1()
        try core.profiles.write(own())
        let b = try boot(from: core, profile: "own")
        #expect(windows(b, "T1").isEmpty)
        #expect(b.state.workspaces.space(of: WindowID(30)) == "1")
        #expect(b.state.workspaces["T2"] == nil)
    }

    /// Held under the name the booting profile claims.
    @Test("A restart into the profile that claims a held T1 moves it")
    func restartClaims() throws {
        let core = try withT1()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces["T1"] != nil)
        try core.profiles.write(own())
        let b = try boot(from: core, profile: "own")
        #expect(b.state.heldSpaces["T1"] == nil)
        #expect(windows(b, "T2") == [WindowID(30)])
        #expect(windows(b, "T1").isEmpty)
    }

    @Test("Two held ones keep their names and their order")
    func heldKeepTheirOrder() throws {
        let core = try withT1()
        try #require(core.makeSpace(beside: "3") == "T2")
        file(31, "T2", in: core)
        try #require(
            order(core) == ["1", "2", "3", "T2", "T1", "4"]
        )
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(order(core).filter { $0.hasPrefix("T") } == ["T2", "T1"])
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        #expect(order(core).filter { $0.hasPrefix("T") } == ["T2", "T1"])
    }

    @Test("A layout pass leaves T3, T1, T2, T4 as they stand")
    func aPassSortsNothing() throws {
        let core = try desk.docked()
        for space in ["1", "2", "2", "3"] {
            try #require(core.makeSpace(beside: SpaceID(space)) != nil)
        }
        let made = ["1", "T1", "2", "T3", "T2", "3", "T4", "4"]
        try #require(order(core) == made)
        core.state.placeSpace("T3", after: "1")
        let moved = ["1", "T3", "T1", "2", "T2", "3", "T4", "4"]
        try #require(order(core) == moved)
        core.retile(pass: .apply)
        core.retile()
        #expect(order(core) == moved)
    }

    @Test("Kept, it has the same name and is no longer temporary")
    func keptKeepsItsName() throws {
        let core = try withT1()
        try #require(core.isTemporary("T1"))
        #expect(core.addSpaceToProfile("T1"))
        #expect(!core.isTemporary("T1"))
        let file = try core.profiles.read(name: "desk")
        #expect(file.orderedSpaces == ["1", "2", "3", "T1", "4"])
    }
}
