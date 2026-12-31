import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's side verbs, and the one door every opener takes
/// (#4166).
@Suite("KiwiHub's side doors (#4166)")
@MainActor
struct KiwiHubSideDoorTests {
    private func run(
        _ core: KiwiCore,
        _ verb: String,
        _ args: JSONValue...
    ) -> CommandResponse {
        core.execute(verb, args: args)
    }

    @Test("a side turned off opens by no door, and says so")
    func offSideStaysShut() {
        let core = makeTestCore()
        var opened: [KiwiHubSide] = []
        var lastApp = 0
        core.uiBridge.onKiwihubShow = { opened.append($0) }
        core.uiBridge.onKiwihubShowLastApp = { lastApp += 1 }
        #expect(
            run(core, "kiwihub.set_side", .string("windows"), .bool(false))
                .isSuccess
        )
        #expect(core.kiwiHubSides == [.shortcuts, .view, .spaces])
        let refused = [
            run(core, "kiwihub.show", .string("windows")),
            run(core, "kiwihub.show_last_app"),
            core.showKiwiHub(.windows),
        ]
        for answer in refused {
            #expect(!answer.isSuccess)
            #expect(answer.error?.contains("windows side is off") == true)
        }
        #expect(opened.isEmpty && lastApp == 0)
        #expect(run(core, "kiwihub.show", .string("view")).isSuccess)
        #expect(opened == [.view])
        #expect(
            run(core, "kiwihub.set_side", .string("windows"), .bool(true))
                .isSuccess
        )
        #expect(run(core, "kiwihub.show_last_app").isSuccess)
        #expect(lastApp == 1)
    }

    @Test("set_side refuses the last side and a bad argument")
    func setSideRefusals() {
        let core = makeTestCore()
        for side in ["windows", "shortcuts", "view"] {
            #expect(
                run(core, "kiwihub.set_side", .string(side), .bool(false))
                    .isSuccess
            )
        }
        #expect(
            run(core, "kiwihub.set_side", .string("spaces"), .bool(false))
                .error == "KiwiHub needs at least one side"
        )
        #expect(core.kiwiHubSides == [.spaces])
        #expect(
            run(core, "kiwihub.set_side", .string("dock"), .bool(true)).error
                == CommandResponse.expected(KiwiHubSide.self).error
        )
        #expect(
            !run(core, "kiwihub.set_side", .string("view")).isSuccess
        )
    }

    @Test("set_side_order takes a list, arguments or nothing")
    func setSideOrder() {
        let core = makeTestCore()
        let verb = "kiwihub.set_side_order"
        let list = JSONValue.array([.string("view"), .string("windows")])
        let expected: [KiwiHubSide] = [
            .view, .windows, .shortcuts, .spaces,
        ]
        #expect(run(core, verb, list).isSuccess)
        #expect(core.kiwiHubSides == expected)
        #expect(run(core, verb).isSuccess)
        #expect(core.kiwiHubSides == KiwiHubSides().shown)
        #expect(
            run(core, verb, .string("view"), .string("windows")).isSuccess
        )
        #expect(core.kiwiHubSides == expected)
        #expect(
            !run(core, verb, .string("view"), .string("view")).isSuccess
        )
        #expect(!run(core, verb, .string("dock")).isSuccess)
        #expect(core.kiwiHubSides == expected)
    }

    /// Old scripts still say "desktops": no alias, and every door
    /// names what it became (#4527).
    @Test("the side's old name is refused with its new one")
    func renamedSideIsNamed() {
        let core = makeTestCore()
        var opened = 0
        core.uiBridge.onKiwihubShow = { _ in opened += 1 }
        let old = JSONValue.string("desktops")
        let answers = [
            run(core, "kiwihub.show", old),
            run(core, "kiwihub.set_side", old, .bool(false)),
            run(core, "kiwihub.set_side_order", .string("view"), old),
            run(core, "kiwihub.set_side_order", .array([old])),
        ]
        for answer in answers {
            #expect(
                answer.error == "\"desktops\" was renamed; use \"spaces\""
            )
        }
        #expect(opened == 0)
        #expect(core.kiwiHubSides == KiwiHubSides().shown)
    }

    @Test("a Lua-owned reload reads the sides init.lua sets now")
    func luaReloadReadsTheFile() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwihub-sides-\(UUID().uuidString)")
        )
        let write = { (lua: String) in
            try FileManager.default.createDirectory(
                at: core.configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try lua.write(
                to: core.configURL,
                atomically: true,
                encoding: .utf8
            )
            core.loadConfig()
        }
        try write(
            "kiwihub.set_side(\"view\", false)\n"
                + "kiwihub.set_side_order({\"spaces\"})\n"
        )
        #expect(!core.isGuiManaged)
        #expect(core.kiwiHubSides == [.spaces, .windows, .shortcuts])
        try write("-- no sides\n")
        #expect(core.kiwiHubSides == KiwiHubSides().shown)
    }
}
