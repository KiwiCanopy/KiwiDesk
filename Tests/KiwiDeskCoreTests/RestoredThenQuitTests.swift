import AppKit
import Testing

@testable import KiwiDeskCore

/// An app hidden across a KiwiDesk restart and then quit leaves
/// nothing behind (#4042): boot names the app of each filing it
/// keeps, so the exit ends it as it ends a window hidden in this
/// session (#3988). `HeldSpaceRestartTests`' desk and boot.
@Suite("A restored filing ends at its app's quit (#4042)", .serialized)
@MainActor
struct RestoredThenQuitTests {
    private let t = HeldSpaceRestartTests()
    private var desk: HeldSpaceDesk { t.desk }
    private let owner: pid_t = 900_301
    private let hidden = WindowID(12)
    private let held = SpaceID(6)

    /// Process B after a restart that window 12, alone in the held
    /// Space 6, sat out hidden, owned by `owner`.
    private func booted(
        reading: WindowSpaceReading = .hosted(4),
        owners: [WindowID: pid_t]? = nil,
        away: AwayWindow? = nil
    ) throws -> KiwiCore {
        let a = try t.unplugged()
        a.handle(.windowHidden(hidden))
        let b = t.boot(
            from: a,
            screens: [desk.builtIn],
            profile: "solo",
            windows: [13, 10, 11],
            session: try t.crossed(a.sessionSnapshot())
        )
        b.state.awayWindows[hidden] = away
        b.desktopMemory.readWindowSpace = { _ in reading }
        b.desktopMemory.readWindowOwners = { [hidden, owner] in
            owners ?? [hidden: owner]
        }
        b.eventLoop.processIdentity.appAt = { pid in
            RunningApp(
                pid: pid,
                activationPolicy: .regular,
                ref: AppRef(bundleID: "com.test.hidden", name: "Hidden")
            )
        }
        b.retireGoneRestoredFilings()
        #expect(b.state.heldSpaces[held] != nil)
        #expect(b.state.rememberedSpaces[hidden] == .restored(held))
        return b
    }

    /// `.unavailable` too: a filing boot cannot judge is kept, so an
    /// exit must still reach it.
    @Test(
        "the app's quit ends the filing and its held Space",
        arguments: [WindowSpaceReading.hosted(4), .unavailable]
    )
    func quitEndsTheFiling(reading: WindowSpaceReading) throws {
        let b = try booted(reading: reading)
        var gone: [JSONValue] = []
        b.bus.addSink { event, data in
            if event == .windowDestroyed { gone.append(data) }
        }
        b.quitApp(owner)
        #expect(b.state.rememberedSpaces[hidden] == nil)
        #expect(b.state.departedOwners.isEmpty)
        #expect(b.state.heldSpaces[held] == nil)
        // The close it is owed, as a window hidden here is (#4046).
        #expect(
            gone == [
                .object([
                    "window_id": .number(12),
                    "app": .string("Hidden"),
                    "bundle_id": .string("com.test.hidden"),
                    "space_id": .string("6"),
                    "reason": .string("closed"),
                    "desktop": .null,
                ])
            ]
        )
    }

    /// A pocketed window is in no Space, so it has a slot and no
    /// filing.
    @Test("the quit ends a window pocketed across the restart")
    func quitEndsThePocketSlot() throws {
        let b = try booted()
        let pocketed = WindowID(30)
        b.state.pocket = [
            PocketSlot(window: pocketed, pid: owner, phase: .pocketed)
        ]
        b.desktopMemory.readWindowOwners = { [owner] in [pocketed: owner] }
        b.retireGoneRestoredFilings()
        #expect(b.state.departedOwners[pocketed]?.kind == .restored)
        b.quitApp(owner)
        #expect(b.state.pocket.isEmpty)
        #expect(b.state.departedOwners.isEmpty)
    }

    @Test("another app's quit keeps the filing")
    func otherQuitKeepsTheFiling() throws {
        let b = try booted()
        b.quitApp(owner + 1)
        #expect(b.state.rememberedSpaces[hidden] == .restored(held))
        #expect(b.state.heldSpaces[held] != nil)
    }

    /// A late adoption is no unhide: only a hide this session saw
    /// makes an arrival one.
    @Test("a restored window's arrival is no return from a hide")
    func arrivalIsNoUnhide() throws {
        let b = try booted()
        #expect(b.state.departedOwners[hidden]?.kind == .restored)
        let effects = b.state.apply(.windowCreated(desk.window(12)))
        #expect(!effects.returnedFromHide)
        #expect(b.state.departedOwners.isEmpty)
        #expect(b.state.workspaces.space(of: hidden) == held)
    }

    @Test("a filing whose owner nothing names is kept, unowned")
    func unnamedOwnerIsKept() throws {
        let b = try booted(owners: [:])
        #expect(b.state.departedOwners.isEmpty)
    }

    @Test("an away window keeps its own record alone")
    func awayWindowIsSkipped() throws {
        let b = try booted(
            away: AwayWindow(
                id: hidden,
                pid: owner,
                appName: "Hidden",
                appBundleID: nil,
                nativeSpace: 4
            )
        )
        #expect(b.state.departedOwners.isEmpty)
    }

    @Test("a hide recorded before the judge keeps its kind")
    func hideIsNotOverwritten() throws {
        let b = try booted()
        b.state.departedOwners[hidden] = .init(
            pid: owner,
            app: "Hidden",
            bundleID: nil,
            kind: .hidden
        )
        b.retireGoneRestoredFilings()
        #expect(b.state.departedOwners[hidden]?.kind == .hidden)
    }

    @Test("a filing dropped later takes its owner along")
    func droppedFilingForgetsItsOwner() throws {
        let b = try booted()
        b.desktopMemory.readWindowSpace = { _ in .gone }
        b.retireGoneRestoredFilings()
        #expect(b.state.departedOwners.isEmpty)
    }
}
