import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What `init.lua` may do and what it may not (#4167).
extension ClipboardCommandTests {
    /// A callback of a reload's own event runs after the recorder's
    /// load, and is told apart from a shortcut.
    @Test("while the config loads a setter holds and is never saved")
    func whileLoading() async {
        await start()
        core.clipboard.whileReloading {
            for (verb, args) in Self.setters {
                let answer = core.execute("clipboard." + verb, args: args)
                #expect(answer.isSuccess, "\(verb)")
            }
        }
        #expect(core.clipboardSettings == Self.changed)
        #expect(file?.removeAfter == .week)
        #expect(file?.historyLimit == 1_000)
        #expect(core.luaSetsClipboard(.historyLimit(0)))
        // Saved over init.lua's: the answer says it will not last.
        #expect(
            run("set_history_limit", .number(9)).data?.stringValue?
                .contains("deleted") == true
        )
        let harmless = run("set_merge_within", .number(1)).data?.stringValue
        #expect(harmless?.contains("init.lua") == true)
        #expect(harmless?.contains("deleted") == false)
        #expect(file?.historyLimit == 9)
    }

    @Test("init.lua may set, and neither switch, clear nor open")
    func actsWhileLoading() async {
        await start("kiwi")
        let acts: [(String, [JSONValue])] = [
            ("switch_history", [.bool(false)]),
            ("switch_history", [.bool(true)]),
            ("clear_history", [.string("all"), .bool(true)]),
            ("use_default_settings", []), ("retry", []),
        ]
        core.clipboard.whileReloading {
            for (verb, args) in acts {
                let error = core.execute("clipboard." + verb, args: args)
                    .error
                #expect(error?.contains("init.lua") == true, "\(verb)")
                #expect(error?.contains("command line") == true, "\(verb)")
            }
        }
        #expect(core.isClipboardOn)
        #expect(await count() == 1)
        #expect(current["last_clear"] == .null)
    }

    private func load(_ lua: String) throws {
        try FileManager.default.createDirectory(
            at: core.configURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try lua.write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
    }

    /// The run itself, and an event the reload sends once it is over.
    @Test("a real init.lua holds a value and its acts are refused")
    func realLoad() async throws {
        await start("kiwi")
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: frame,
                visibleFrame: frame
            )
        )
        var events: [Bool] = []
        _ = core.bus.addSink { [core] event, _ in
            guard event == .layoutChange else { return }
            events.append(
                core.execute("clipboard.switch_history", args: [.bool(false)])
                    .isSuccess
            )
        }
        let line = "clipboard.set_history_limit(250)\n"
        try load(line + "KiwiDesk.set_mode(\"1\", \"stack\")\n")
        try load(
            line + "KiwiDesk.set_mode(\"1\", \"monocle\")\n"
                + "clipboard.switch_history(false)\n"
        )
        #expect(!events.isEmpty)
        #expect(!events.contains(true))
        #expect(core.isClipboardOn)
        #expect(await count() == 1)
        #expect(core.clipboardSettings.historyLimit == 250)
        #expect(file?.historyLimit == 1_000)
        try load("-- nothing\n")
        #expect(core.clipboardSettings.historyLimit == 1_000)
        #expect(!core.luaSetsClipboard(.historyLimit(1)))
    }
}
