import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A profile command names an unknown profile in one English line,
/// never the system's localized file error (#4458).
@Suite("Unknown profile names (#4458)", .serialized)
@MainActor
struct UnknownProfileCommandTests {
    @Test(
        "every command that opens a profile by name",
        arguments: [
            ("load_profile", ["Nope"]),
            ("delete_profile", ["Nope"]),
            ("set_default_profile", ["Nope"]),
            ("rename_profile", ["Nope", "Work"]),
            ("copy_profile", ["Nope", "Work"]),
            ("claim_monitor_set", ["Nope", "A:100x100"]),
        ]
    )
    func namesTheProfile(command: String, args: [String]) throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4458-\(UUID().uuidString)")
        )
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        try core.persistProfile(named: "Desk", modes: nil)
        #expect(
            core.execute(command, args: args.map { .string($0) })
                == .fail("unknown profile: Nope")
        )
        #expect(core.profiles.list() == ["Desk"])
    }
}
