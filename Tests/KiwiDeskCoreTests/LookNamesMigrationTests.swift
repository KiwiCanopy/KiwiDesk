import Foundation
import Testing

@testable import KiwiDeskCore

/// Taskbar is Kiwi 11 and Classic is KiwiOS 09 (#3927) in every
/// stored value naming one, from the formats 6.2.1 stamped, and a
/// saved look already so named makes way. Fixtures are the
/// encoder's own output, the old names put back.
@Suite("Look names migration (#3927)")
struct LookNamesMigrationTests {
    private typealias Migration = ConfigMigration

    private static let picture =
        String(repeating: "a", count: 64) + ".png"

    /// The encoder's bytes at `format`, new names spelled old.
    private func old<T: Encodable>(
        _ value: T,
        format: Int
    ) throws -> Data {
        let data = try JSONEncoder().encode(value)
        var root = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        root["format"] = format
        return try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    private func worn(_ name: String) -> TilingSettings {
        var settings = TilingSettings()
        settings.lookWallpaper = .drawn(look: name, [1: Self.picture])
        return settings
    }

    private func config(_ lua: String, drawn: String) -> GuiConfig {
        var config = GuiConfig()
        config.look = LookBody(of: worn(drawn))
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "alt+1", lua: lua)]
            )
        ]
        return config
    }

    private func profile(drawn: String) -> Profile {
        Profile(
            name: "Work",
            monitorSets: [],
            spaceModes: [:],
            settings: worn(drawn)
        )
    }

    private func look(_ name: String, drawn: String? = nil) -> ShelfLook {
        ShelfLook(
            name: name,
            style: ["kiwishelf.thickness": .number(40)],
            colors: [:],
            wallpaper: drawn.map { .drawn(look: $0, [1: Self.picture]) }
        )
    }

    private func text(_ data: Data?) throws -> String {
        String(decoding: try #require(data), as: UTF8.self)
            .replacingOccurrences(of: "\\/", with: "/")
    }

    private func drawnName(_ data: Data?) throws -> Set<String> {
        Set(
            Migration.captures(
                "\"drawn\"\\s*:\\s*\"([^\"]*)\"",
                in: try text(data)
            )
        )
    }

    @Test(
        "gui.json's drawn look and its exact calls take the new name",
        arguments: [("Taskbar", "Kiwi 11"), ("Classic", "KiwiOS 09")]
    )
    func guiCrosses(_ was: String, _ now: String) throws {
        for prefix in ["", "KiwiDesk."] {
            let data = try old(
                config("\(prefix)look.apply(\"\(was)\")", drawn: was),
                format: 29
            )
            let out = Migration.migrated(data)
            #expect(try drawnName(out) == [now])
            let read = try JSONDecoder().decode(
                GuiConfig.self,
                from: #require(out)
            )
            #expect(
                read.layers.first?.bindings.first?.lua
                    == "\(prefix)look.apply(\"\(now)\")"
            )
        }
    }

    /// Only the app's own exact call is a stored value.
    @Test("freer Lua stays the user's")
    func freerLuaStays() throws {
        for lua in [
            "look.apply('Taskbar')", "look.apply( \"Taskbar\" )",
            "look.apply(\"Taskbar\"); focus(\"left\")",
            "look.save(\"Taskbar\")", "look.apply(\"Tiler\")",
        ] {
            #expect(Migration.renamedLookCall(lua) == nil, "\(lua)")
            let data = try old(config(lua, drawn: "Tiler"), format: 29)
            let read = try JSONDecoder().decode(
                GuiConfig.self,
                from: #require(Migration.migrated(data))
            )
            #expect(read.layers.first?.bindings.first?.lua == lua)
        }
    }

    @Test("a profile's drawn look crosses")
    func profileCrosses() throws {
        let data = try old(profile(drawn: "Classic"), format: 49)
        #expect(try drawnName(Migration.migrated(data)) == ["KiwiOS 09"])
    }

    @Test("a saved look gives up a name that is now bundled")
    func savedLookMakesWay() throws {
        let looks = LookDocument(looks: [
            look("Kiwi 11", drawn: "Taskbar"), look("Kiwi 11 2"),
            look("KiwiOS 09"), look("Mine"),
        ])
        let out = try #require(
            Migration.migrated(try old(looks, format: 6))
        )
        let read = try JSONDecoder().decode(LookDocument.self, from: out)
        #expect(
            read.looks.map(\.name)
                == ["Kiwi 11 3", "Kiwi 11 2", "KiwiOS 09 2", "Mine"]
        )
        #expect(try drawnName(out) == ["Kiwi 11"])
        // Alone in gui.json its shortcut cannot see the library.
        #expect(
            Migration.renamedLookCall("look.apply(\"Kiwi 11\")")
                == "look.apply(\"Kiwi 11 2\")"
        )
    }

    /// Above its own formats `Kiwi 11` is the bundled look.
    @Test("the step stands down at the formats it introduced")
    func standsDown() throws {
        let call = "look.apply(\"Kiwi 11\")"
        let gui = try old(config(call, drawn: "Tiler"), format: 30)
        #expect(Migration.migratingLookNames(gui) == nil)
        let looks = LookDocument(looks: [look("Kiwi 11")])
        #expect(
            Migration.migratingLookNames(try old(looks, format: 7)) == nil
        )
        let profile = try old(profile(drawn: "Taskbar"), format: 50)
        #expect(Migration.migratingLookNames(profile) == nil)
    }

    @Test("a backup crosses in its config, profiles and looks")
    func bundleCrosses() throws {
        let bundle = SetupBundle(
            writtenBy: "6.2.1",
            config: config("look.apply(\"Taskbar\")", drawn: "Taskbar"),
            profiles: [profile(drawn: "Classic")],
            palettes: [],
            looks: [look("Kiwi 11", drawn: "Taskbar")]
        )
        let out = Migration.migrated(try old(bundle, format: 62))
        #expect(try drawnName(out) == ["Kiwi 11", "KiwiOS 09"])
        let read = try text(out)
        #expect(read.contains("look.apply(\\\"Kiwi 11\\\")"))
        #expect(read.contains("\"Kiwi 11 2\""))
        #expect(!read.contains("Taskbar") && !read.contains("Classic"))
    }

    /// The library beside it says which number the look took.
    @Test("a backup's shortcut follows its look to the same name")
    func bundleCallFollows() throws {
        for (names, now) in [
            (["Kiwi 11", "Kiwi 11 2"], "Kiwi 11 3"),
            (["Mine"], "Kiwi 11"),
        ] {
            let bundle = SetupBundle(
                writtenBy: "6.2.1",
                config: config("look.apply(\"Kiwi 11\")", drawn: "Tiler"),
                profiles: [],
                palettes: [],
                looks: names.map { look($0) }
            )
            let out = Migration.migrated(try old(bundle, format: 62))
            #expect(
                try text(out).contains("look.apply(\\\"\(now)\\\")"),
                "\(names)"
            )
        }
    }

    @Test("an exported look file's drawn look crosses in memory")
    func exportCrosses() throws {
        let file = LookExport(look: look("Kiwi 11", drawn: "Taskbar"))
        let out = Migration.crossingLookExport(
            try old(file, format: 6),
            from: 6
        )
        let read = try JSONDecoder().decode(LookExport.self, from: out)
        #expect(read.look.name == "Kiwi 11")
        #expect(try drawnName(out) == ["Kiwi 11"])
        let current = try old(file, format: 7)
        #expect(Migration.crossingLookExport(current, from: 7) == current)
    }

    /// The values no name rename reaches keep the user's bytes.
    @Test("the rename edits the text where it stands")
    func keepsTheUsersBytes() throws {
        let file = """
            { "format" : 29,  "look" : { "wallpaper" :
              { "1" : "x", "drawn" : "Taskbar" } } }
            """
        let out = try text(Migration.migratingLookNames(Data(file.utf8)))
        #expect(
            out == file.replacingOccurrences(of: "Taskbar", with: "Kiwi 11")
        )
    }
}
