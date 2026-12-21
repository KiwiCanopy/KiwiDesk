import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A table typed as JSON text lands as the Lua table does (#3998):
/// the CLI, the socket and MCP pass every argument as a string, so
/// each decoder family that reads a table also reads its JSON.
@Suite("JSON table arguments (#3998)", .serialized)
@MainActor
struct JSONTableArgumentTests {
    /// `verb` run on two fresh cores, once with `lua` and once with
    /// `cli`: both succeed, change what `read` shows, and agree.
    private func lands(
        _ verb: String,
        lua: [JSONValue],
        cli: [JSONValue],
        make: () throws -> KiwiCore = { makeTestCore() },
        read: (KiwiCore) -> String
    ) throws {
        let fromLua = try make()
        let before = read(fromLua)
        let luaReply = fromLua.execute(verb, args: lua)
        #expect(luaReply.isSuccess, "\(luaReply.error ?? "")")
        let fromCLI = try make()
        let cliReply = fromCLI.execute(verb, args: cli)
        #expect(cliReply.isSuccess, "\(cliReply.error ?? "")")
        #expect(read(fromLua) != before)
        #expect(read(fromCLI) == read(fromLua))
    }

    @Test("a JSON object or array string reads as its table")
    func accessors() {
        let table = JSONValue.object(["top": .number(4)])
        #expect(table.objectValue == ["top": .number(4)])
        #expect(
            JSONValue.string(#" {"top": 4} "#).objectValue
                == ["top": .number(4)]
        )
        #expect(
            JSONValue.string(#"["a", 1]"#).arrayValue
                == [.string("a"), .number(1)]
        )
        // Text that is no JSON, or JSON of the other shape, is none.
        for text in ["800pt", "{top=4}", "[1,", #"["a"]"#, "4", ""] {
            #expect(JSONValue.string(text).objectValue == nil)
        }
        for text in ["focus", #"{"a":1}"#, "1,2", "[1,"] {
            #expect(JSONValue.string(text).arrayValue == nil)
        }
    }

    @Test("set_gap_global takes a per-edge gap table as JSON")
    func gaps() throws {
        try lands(
            "set_gap_global",
            lua: [.object(["top": .number(4), "inner_vertical": .number(2)])],
            cli: [.string(#"{"top":4,"inner_vertical":2}"#)]
        ) { "\($0.tiler.settings.gapsGlobal)" }
    }

    @Test("gesture.bind takes a split table as JSON")
    func gestureSplit() {
        let table = KiwiCore.gestureAction(
            .object(["left_right": .string("space"), "up": .string("x()")])
        )
        #expect(table != nil)
        #expect(
            KiwiCore.gestureAction(
                .string(#"{"left_right":"space","up":"x()"}"#)
            ) == table
        )
    }

    @Test("maximize.set_share takes a points table as JSON")
    func maximizeLength() throws {
        try lands(
            "maximize.set_share",
            lua: [
                .string("height"), .object(["points": .number(1100)]),
                .string("laptop"),
            ],
            cli: [
                .string("height"), .string(#"{"points":1100}"#),
                .string("laptop"),
            ]
        ) { "\($0.tiler.settings.maximize.heightShare[.laptop] as Any)" }
    }

    @Test("set_mode_cycle takes its list as JSON")
    func modeCycle() throws {
        try lands(
            "set_mode_cycle",
            lua: [.array([.string("stack"), .string("bsp")])],
            cli: [.string(#"["stack","bsp"]"#)]
        ) { "\($0.modeCycle.list)" }
    }

    @Test("kiwivision.set_never_dimmed takes its list as JSON")
    func neverDimmed() throws {
        try lands(
            "kiwivision.set_never_dimmed",
            lua: [.array([.string("Mail"), .string("com.x")])],
            cli: [.string(#"["Mail","com.x"]"#)]
        ) { "\($0.appWide.visionNeverDimmed)" }
    }

    @Test("focus_spaces takes its list as JSON, then a focus")
    func focusSpaces() throws {
        try lands(
            "focus_spaces",
            lua: [.array([.string("4"), .string("3")]), .string("3")],
            cli: [.string(#"["4","3"]"#), .string("3")],
            make: Self.splitCore
        ) {
            let shown = $0.state.workspaces.visibleSpaces
                .map(\.raw).sorted()
            return "\(shown) \($0.state.workspaces.activeSpace?.raw ?? "")"
        }
    }

    @Test("set_display_areas takes its rects as JSON")
    func areaRects() throws {
        let wide = Self.wide
        try lands(
            "set_display_areas",
            lua: [
                .number(1),
                .array([
                    .object([
                        "x": .number(0), "y": .number(0),
                        "w": .number(3440), "h": .number(720),
                    ]),
                    .object([
                        "x": .number(0), "y": .number(720),
                        "w": .number(3440), "h": .number(720),
                        "name": .string("Calls"),
                    ]),
                ]),
            ],
            cli: [
                .string("1"),
                .string(
                    #"[{"x":0,"y":0,"w":3440,"h":720},"#
                        + #"{"x":0,"y":720,"w":3440,"h":720,"#
                        + #""name":"Calls"}]"#
                ),
            ],
            make: {
                let core = makeTestCore()
                core.state.workspaces.upsertDisplay(wide)
                return core
            }
        ) {
            let split = $0.tiler.settings.displayAreas.split(
                on: wide.fingerprint,
                order: $0.liveScreenOrder,
                floors: .unfloored
            )
            return "\(split?.areas as Any)"
        }
    }

    @Test("shortcut.set takes the command's arguments as JSON")
    func shortcutArguments() throws {
        try lands(
            "shortcut.set",
            lua: [
                .string("ctrl+alt+h"), .string("focus"),
                .array([.string("left")]),
            ],
            cli: [
                .string("ctrl+alt+h"), .string("focus"),
                .string(#"["left"]"#),
            ],
            make: { try KeepFixture.core() }
        ) { Self.boundLua($0, combo: "control+option+h") }
    }

    @Test("shortcut.set_sequence_key takes its path as JSON")
    func sequencePath() {
        let lua = SequenceKeyEdit.path(.array([.string("w"), .string("h")]))
        #expect(lua == ["w", "h"])
        #expect(SequenceKeyEdit.path(.string(#"["w","h"]"#)) == lua)
    }

    @Test("define_lineup and define_lens keep their JSON")
    func handCopiesStay() throws {
        try lands(
            "kiwivision.define_lens",
            lua: [
                .object([
                    "name": .string("Writing"),
                    "apps": .array([.string("test.kiwi.notes")]),
                ])
            ],
            cli: [.string(#"{"name":"Writing","apps":["test.kiwi.notes"]}"#)]
        ) { "\($0.appWide.visionLenses.map(\.name))" }
        try lands(
            "define_lineup",
            lua: [.string("Mail"), .object(["1/1": .string("1")])],
            cli: [.string("Mail"), .string(#"{"1/1":"1"}"#)]
        ) { "\($0.lineups.effective.map(\.name))" }
    }

    @Test("define_lens text that is no JSON object keeps its refusal")
    func lensRefusal() {
        let reply = makeTestCore().execute(
            "kiwivision.define_lens",
            args: [.string("{name: Writing}")]
        )
        #expect(reply.error?.hasPrefix("not a lens: ") == true)
    }

    private static let wide = Display(
        id: DisplayID(903_998),
        name: "Wide",
        frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
    )

    /// One screen split side by side: Spaces 1 and 4 left, 2 and 3
    /// right; 1 shown left and focused, 2 shown right.
    private static func splitCore() throws -> KiwiCore {
        let core = makeTestCore()
        let split = try #require(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide)
        )
        core.state.workspaces.setAreaSplits([wide.fingerprint: split])
        core.state.workspaces.upsertDisplay(wide)
        let areas = core.state.workspaces.placements(of: wide.id).map(\.id)
        try #require(areas.count == 2)
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        return core
    }

    private static func boundLua(_ core: KiwiCore, combo: String) -> String {
        let rows =
            core.guiConfigStore.load()?.layers.first(where: \.isDefault)?
            .bindings ?? []
        return rows.first { $0.combo == combo }?.lua ?? ""
    }
}
