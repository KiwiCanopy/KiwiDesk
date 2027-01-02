import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

private typealias F = BootRestoreFixture

/// A held Space whose profile is renamed or deleted (#4612): it goes
/// home under the new name, or stays as a temporary Space.
@Suite("Held Spaces of a renamed or deleted profile (#4612)", .serialized)
@MainActor
struct HeldSpaceProfileGoneTests: CrossSessionFixture {
    private let desk = HeldSpaceDesk()
    private let inT1 = WindowID(30)

    private func run(_ verb: String, _ name: String, _ core: KiwiCore) {
        #expect(core.execute(verb, args: [.string(name)]).isSuccess)
    }

    /// T1 with window 30 in it, made in the live profile.
    private func addT1(_ core: KiwiCore) throws {
        try #require(core.makeSpace(beside: "1") == "T1")
        core.state.windows.upsert(desk.window(30))
        core.state.workspaces.add(inT1, to: "T1")
    }

    private func onBoth(_ name: String, _ spaces: [SpaceID]) -> Profile {
        desk.profile(
            name,
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: spaces
        )
    }

    /// `desk`'s T1, 3 and 4 held while `other` is live on both
    /// screens.
    private func switchedAway() throws -> KiwiCore {
        let core = try desk.docked()
        try addT1(core)
        try core.profiles.write(onBoth("other", ["1", "2"]))
        run("load_profile", "other", core)
        try #require(core.state.heldSpaces["T1"] != nil)
        try #require(core.state.heldSpaces["4"]?.isTemporary == false)
        return core
    }

    /// `both`, which covers the two screens and the built-in alone,
    /// live with T1 on the DELL. `solo` has been live before, so a
    /// later apply of it is a switch.
    private func coveringBoth() throws -> KiwiCore {
        let core = try desk.docked()
        for id in desk.ids([10, 11, 12]) {
            core.state.workspaces.add(id, to: "1")
        }
        var both = desk.profile(
            "both",
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: ["1", "2"]
        )
        both.upsert(MonitorSet(monitors: [desk.builtIn.fingerprint]))
        try core.profiles.write(both)
        run("load_profile", "solo", core)
        run("load_profile", "both", core)
        try addT1(core)
        core.spacePins["T1"] = desk.dell.fingerprint
        core.resolveSpaceDisplays()
        return core
    }

    private func applyStandard(_ core: KiwiCore) throws {
        let composed = try #require(
            ProfileComposition.compose(
                displays: core.state.workspaces.allDisplays,
                mainID: nil
            )
        )
        core.apply(composed: composed, forceRetile: true)
        try #require(core.liveArrangement != nil)
    }

    private func expectTemporaryT1(
        _ core: KiwiCore,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.heldSpaces["T1"] == nil,
            sourceLocation: sourceLocation
        )
        #expect(core.isTemporary("T1"), sourceLocation: sourceLocation)
        #expect(
            core.state.workspaces["T1"]?.windows == [inT1],
            sourceLocation: sourceLocation
        )
        // Armed, so emptying it ends it as any temporary Space.
        #expect(
            core.state.temporaryArmed.contains("T1"),
            sourceLocation: sourceLocation
        )
    }

    @Test("switched away, the renamed profile takes its Spaces back")
    func renameThenLoad() throws {
        let core = try switchedAway()
        try core.renameProfile(from: "desk", to: "office")
        #expect(
            core.state.heldSpaces["T1"]?.arrangement == .profile("office")
        )
        run("load_profile", "office", core)
        expectTemporaryT1(core)
        #expect(core.state.heldSpaces.isEmpty)
        #expect(desk.members(core, 4) == desk.ids([12]))
    }

    @Test("a rename leaves another profile's hold alone")
    func renameOfAnother() throws {
        let core = try switchedAway()
        try core.renameProfile(from: "solo", to: "alone")
        #expect(core.state.heldSpaces["T1"]?.arrangement == .profile("desk"))
    }

    @Test("unplugged, renamed and plugged in again, the Space returns")
    func renameWhileUnplugged() throws {
        let core = try coveringBoth()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.profiles.currentName == "both")
        try #require(core.state.heldSpaces["T1"] != nil)
        // `an`, ahead of `desk` by name, which has the two screens too.
        try core.renameProfile(from: "both", to: "an")
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        try #require(core.profiles.currentName == "an")
        expectTemporaryT1(core)
        #expect(core.state.workspaces.display(of: "T1") == desk.dell.id)
    }

    @Test(
        "a login's late windows still pair after a rename",
        .enabled(if: NSScreen.main != nil)
    )
    func renameKeepsTheLoginMatch() throws {
        let core = try #require(boot([]))
        try core.profiles.save(
            core.buildProfile(name: "A", modes: nil, isStarterSetup: false)
        )
        try #require(core.profiles.currentName == "A")
        leave(previous([(F.hidden, "app.zen", "Zen")]), in: core)
        arrange(core)
        try #require(core.state.crossSession.isOpen)
        try core.renameProfile(from: "A", to: "B")
        core.handle(.windowCreated(window(30, "app.zen", "Zen")))
        #expect(space(core, 30) == F.hidden)
    }

    @Test("a deletion ends the hold and moves no window")
    func deletionReleases() throws {
        let core = try switchedAway()
        let before = core.state.workspaces.allSpaces
        run("delete_profile", "desk", core)
        #expect(core.profiles.currentName == "other")
        #expect(core.state.heldSpaces.isEmpty)
        expectTemporaryT1(core)
        #expect(core.isTemporary("4"))
        #expect(core.state.workspaces.allSpaces == before)
        #expect(core.spaceDeleteBlock("T1") == .hasWindows)
        #expect(core.canAddToProfile("T1"))
        // A later profile of that name takes nothing over.
        try core.profiles.write(onBoth("desk", ["1", "2", "3", "4"]))
        run("load_profile", "desk", core)
        #expect(
            core.state.heldSpaces["T1"]?.arrangement == .profile("other")
        )
    }

    @Test("a deletion keeps the sizes of the Space it releases")
    func deletionKeepsSizes() throws {
        let core = try switchedAway()
        core.writeMasterRatio(0.7, for: "T1")
        core.desktopMemory.owedSizeChecks = [
            SizeCheck(owner: .profile("desk"), space: "T1", desktop: 4)
        ]
        var slot = PocketSlot(window: WindowID(2), phase: .pocketed)
        slot.place = .init(
            space: "T1",
            arrangement: .profile("desk"),
            rank: 0
        )
        core.state.pocket = [slot]
        core.releaseHolds { $0 == "desk" }
        #expect(core.sessionRatios(of: "T1").masterRatio == 0.7)
        #expect(
            core.desktopMemory.owedSizeChecks == [
                SizeCheck(owner: .profile("other"), space: "T1", desktop: 4)
            ]
        )
        #expect(
            core.state.pocket.first?.place?.arrangement == .profile("other")
        )
    }

    @Test("the deletion itself forgets only what no Space kept")
    func deletionForgetsAfterTheRelease() throws {
        let core = try switchedAway()
        core.writeMasterRatio(0.7, for: "T1")
        run("delete_profile", "desk", core)
        #expect(core.sessionRatios(of: "T1").masterRatio == 0.7)
    }

    /// Released ahead of that switch, the Space would be held again,
    /// for the profile it leaves.
    @Test("a deletion that switches profiles leaves the Space unheld")
    func deletionThatSwitches() throws {
        let core = try switchedAway()
        // Ahead of `other` by name, so the deletion's match picks it.
        try core.profiles.write(onBoth("an", ["1", "2"]))
        run("delete_profile", "desk", core)
        try #require(core.profiles.currentName == "an")
        expectTemporaryT1(core)
    }

    /// Nothing is live ahead of the next profile's apply, which would
    /// forward a Space released by then.
    @Test("deleting the live profile keeps the Space it held")
    func liveDeletionKeepsTheSpace() throws {
        let core = try coveringBoth()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces["T1"] != nil)
        run("delete_profile", "both", core)
        try #require(core.profiles.currentName == "solo")
        expectTemporaryT1(core)
    }

    /// With nothing live no Space is temporary, and the next load would
    /// forward one nobody holds.
    @Test("with no profile left to load, the hold waits for the next load")
    func deletionWithNothingLive() throws {
        let core = try coveringBoth()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces["T1"] != nil)
        run("delete_profile", "solo", core)
        run("delete_profile", "both", core)
        try #require(core.liveArrangement == nil)
        #expect(core.state.heldSpaces["T1"] != nil)
        try core.profiles.write(
            desk.profile(
                "late",
                screens: [desk.builtIn.fingerprint],
                spaces: ["1"]
            )
        )
        run("load_profile", "late", core)
        expectTemporaryT1(core)
    }

    /// A restored backup and a sync replace the files, no deletion.
    @Test("an apply ends the hold of a profile whose file is gone")
    func applyReleases() throws {
        let core = try switchedAway()
        try core.profiles.delete(name: "desk")
        run("load_profile", "other", core)
        expectTemporaryT1(core)
    }

    /// The hold carries the name stored in the file.
    @Test("a file renamed by hand ends no hold")
    func renamedFileKeepsHolds() throws {
        let core = try switchedAway()
        try FileManager.default.moveItem(
            at: core.profiles.fileURL(name: "desk"),
            to: core.profiles.fileURL(name: "office")
        )
        run("load_profile", "other", core)
        #expect(core.state.heldSpaces["T1"]?.arrangement == .profile("desk"))
    }

    @Test("a Standard's apply ends it too")
    func standardReleases() throws {
        let core = try switchedAway()
        try core.profiles.delete(name: "desk")
        try applyStandard(core)
        expectTemporaryT1(core)
    }

    @Test("a released Space keeps its icon, and a newer one wins")
    func releaseKeepsTheIcon() throws {
        let core = try desk.docked()
        try addT1(core)
        core.tiler.settings.spaceIcons = ["T1": "star", "4": "moon"]
        try core.profiles.write(onBoth("other", ["1", "2"]))
        run("load_profile", "other", core)
        try #require(core.state.heldSpaces["T1"]?.icon == "star")
        try #require(core.tiler.settings.spaceIcons["T1"] == nil)
        core.tiler.settings.spaceIcons["4"] = "sun"
        run("delete_profile", "desk", core)
        #expect(core.tiler.settings.spaceIcons["T1"] == "star")
        #expect(core.tiler.settings.spaceIcons["4"] == "sun")
    }

    @Test("restoring the Starter keeps its holds")
    func starterRestoreKeepsHolds() throws {
        let core = try desk.docked()
        try core.guiConfigStore.save(GuiConfig())
        var starter = try core.profiles.read(name: "desk")
        starter.isStarterSetup = true
        try core.profiles.write(starter)
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.profiles.currentName == "solo")
        try #require(core.state.heldSpaces.count == 2)
        core.forgetArrangementSession(.profile("desk"))
        #expect(core.state.heldSpaces.count == 2)
        // The DELL is away, so a restore has nothing to send home.
        try core.restoreStarter(named: "desk")
        #expect(
            core.state.heldSpaces.values.filter {
                $0.arrangement == .profile("desk")
            }.count == 2
        )
    }

    @Test("a start ends the hold of a profile that is gone")
    func bootReleases() throws {
        let t = HeldSpaceRestartTests()
        let a = try t.unplugged()
        let session = try t.crossed(a.sessionSnapshot())
        try a.profiles.delete(name: "desk")
        let b = t.boot(
            from: a,
            screens: [desk.builtIn],
            profile: "solo",
            session: session
        )
        #expect(b.state.heldSpaces.isEmpty)
        #expect(b.isTemporary("5") && b.isTemporary("6"))
        #expect(desk.members(b, 5) == desk.ids([10, 11]))
        #expect(desk.members(b, 6) == desk.ids([12]))
    }

    /// An unreadable folder lists empty as well.
    @Test("an apply that finds no profile listed ends no hold")
    func emptyListingKeepsHolds() throws {
        let core = try switchedAway()
        for name in core.profiles.list() {
            try core.profiles.delete(name: name)
        }
        try applyStandard(core)
        #expect(core.state.heldSpaces["T1"]?.arrangement == .profile("desk"))
    }
}
