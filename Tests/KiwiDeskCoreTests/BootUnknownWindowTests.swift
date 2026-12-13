import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

private typealias F = BootRestoreFixture

/// Which windows the boot tail's filing (#3852) leaves where the
/// replay put them: one the session files only as a pending
/// filing (#2008) is known, and one whose app still has an
/// unpaired cross-session record (#1385) may yet be the session's.
@Suite("Known windows at boot keep their Space (#3852)")
@MainActor
struct BootUnknownWindowTests: CrossSessionFixture {
    private static let carried = WindowID(14)

    /// A window away at the stop, filed only as Space 1's pending
    /// filing, is back up at the scan: it stays in Space 1.
    @Test(
        "A pending filing the scan tracked stays in its Space",
        .enabled(if: NSScreen.main != nil)
    )
    func pendingFilingStays() throws {
        let desk: [F.Window] = [
            .init(id: WindowID(1), space: F.shown, frame: Self.frame),
            .init(id: WindowID(11), space: F.hidden, frame: Self.frame),
        ]
        let a = try #require(F.processA(desk))
        a.state.rememberedSpaces[Self.carried] = .departed(F.shown)
        a.state.workspaces.activate(F.hidden)
        let session = try F.crossed(a.sessionSnapshot())
        #expect(!session.windows.contains { $0.windowID == Self.carried })
        let back = F.Window(
            id: Self.carried,
            space: F.shown,
            frame: Self.frame
        )
        let (core, _) = try #require(
            F.processB(desk + [back], left: [:], session: session)
        )
        #expect(core.state.workspaces.activeSpace == F.hidden)
        #expect(core.state.workspaces.space(of: Self.carried) == F.shown)
        #expect(core.state.workspaces.space(of: WindowID(1)) == F.shown)
    }

    @Test(
        "An app still awaiting a pair stays; an unrecorded one moves",
        .enabled(if: NSScreen.main != nil)
    )
    func pendingAppStays() throws {
        let core = try #require(
            boot([window(10, "com.a", "A"), window(11, "com.z", "Z")])
        )
        // Two records and one live window: no pair before the
        // title pass, so `com.a` stays pending.
        var file = previous([
            (F.hidden, "com.a", "A"), (F.hidden, "com.a", "B"),
        ])
        file.activeSpace = F.hidden.raw
        leave(file, in: core)
        arrange(core)
        #expect(core.state.crossSession.isOpen)
        #expect(core.state.workspaces.activeSpace == F.hidden)
        #expect(space(core, 10) == F.shown)
        #expect(space(core, 11) == F.hidden)
    }

    /// Each list a snapshot files a window by names it: a frame
    /// record, a member, a pending filing and a held filing.
    @Test("Every list that files a window names it")
    func everyFilingNames() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let hold = StateSnapshot.HeldRecord(
            origin: HeldOrigin(
                name: "3",
                screen: "S:1x1",
                icon: nil,
                arrangement: nil
            ),
            remembered: [WindowID(4)]
        )
        let snapshot = StateSnapshot(
            windows: [.init(id: WindowID(1), frame: frame)],
            spaces: [
                .init(space: Space(id: "1", windows: [WindowID(2)])),
                .init(space: Space(id: "2"), pending: [WindowID(3)]),
                .init(space: Space(id: "3"), held: hold),
            ],
            activeSpace: "1"
        )
        #expect(
            snapshot.filedWindows == Set((1...4).map { WindowID($0) })
        )
    }
}
