import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Cores for the keep suites (#1685): GUI-managed or Lua-owned,
/// with a profile that follows the shared look or keeps its own.
/// Per-suite helpers by convention; this one file is shared by the
/// keep suites only because they split at the size ceiling — the
/// app rule suites keep through the same door, and the unsaved-live
/// suite reads the same judgement (#2262).
@MainActor
enum KeepFixture {
    /// A core on one 100x100 screen. With `gui`, `gui.json` exists
    /// and the shared look is crossed from "Work", which follows it.
    static func core(gui: Bool = true) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-keep-\(UUID().uuidString)")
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
        guard gui else { return core }
        try core.guiConfigStore.save(GuiConfig())
        try core.profiles.save(profile("Work"))
        core.prepareSharedLook()
        load("Work", core)
        #expect(core.sharedLook != nil)
        return core
    }

    /// A profile declaring Space 1, with its own look unless told.
    static func profile(
        _ name: String,
        look: LookReference? = .own,
        screen: String = "A:100x100"
    ) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [screen])],
            spaces: ["1"],
            spaceModes: ["1": .bsp],
            settings: TilingSettings(),
            look: look
        )
    }

    static func load(_ name: String, _ core: KiwiCore) {
        #expect(
            core.execute("load_profile", args: [.string(name)]).isSuccess
        )
    }

    /// Marks `file` as written by a KiwiDesk newer than this one.
    static func stampNewer(_ file: URL) throws {
        var root = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file))
                as? [String: Any]
        )
        root["format"] = 9999
        try JSONSerialization.data(withJSONObject: root).write(to: file)
    }

    /// A core per file a newer KiwiDesk wrote: `gui.json`, then a
    /// profile that is not live.
    static func newerFiles(
        _ core: () throws -> KiwiCore,
        other: String = "Home"
    ) throws -> [KiwiCore] {
        try [true, false].map { shared in
            let core = try core()
            try stampNewer(
                shared
                    ? core.guiConfigStore.url
                    : try core.profiles.fileURL(name: other)
            )
            return core
        }
    }

    /// `command` asked over the socket with a change report.
    static func report(
        _ core: KiwiCore,
        _ command: String,
        _ args: [JSONValue] = []
    ) -> CommandResponse {
        core.answer(.reporting(command, args: args))
    }

    /// The touched leaf whose id starts with `prefix`.
    static func leaf(
        _ response: CommandResponse,
        _ prefix: String
    ) -> TouchedLeaf? {
        response.changes?.touched.first { $0.id.hasPrefix(prefix) }
    }
}
