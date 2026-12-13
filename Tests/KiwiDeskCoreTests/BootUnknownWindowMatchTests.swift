import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

private typealias F = BootRestoreFixture

/// The boot tail's unknown-window filing (#3852) under a
/// cross-session match (#1385): a window whose app still has an
/// unpaired record may yet be the session's, so it stays where the
/// scan filed it for the title pass; a window of an app the file
/// never recorded opens in the restored Space.
@Suite("A new window at boot beside a cross-session match (#3852)")
@MainActor
struct BootUnknownWindowMatchTests: CrossSessionFixture {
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
}
