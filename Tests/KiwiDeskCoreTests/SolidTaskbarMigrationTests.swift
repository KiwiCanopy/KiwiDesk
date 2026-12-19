import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The update gives Taskbar's wearers Kiwi 11's solid bar, and
/// leaves any bar or look the user changed (#3927, owner
/// 2026-12-17).
@Suite("Solid Taskbar migration (#3927)")
struct SolidTaskbarMigrationTests {
    private func wearing(_ look: ShelfLook) -> TilingSettings {
        var settings = TilingSettings()
        look.apply(to: &settings)
        return settings
    }

    private func old<T: Encodable>(
        _ value: T,
        format: Int
    ) throws -> Data {
        var root = try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(value)
            ) as? [String: Any]
        )
        root["format"] = format
        return try JSONSerialization.data(withJSONObject: root)
    }

    private func profile(_ settings: TilingSettings) -> Profile {
        Profile(
            name: "Work",
            monitorSets: [],
            spaceModes: [:],
            settings: settings
        )
    }

    /// `settings` as this step leaves them; the run through
    /// `migrated` is `LookColorsMigrationTests`'.
    private func crossed(_ settings: TilingSettings) throws -> TilingSettings {
        let data = try old(profile(settings), format: 49)
        let out = ConfigMigration.migratingSolidTaskbar(data) ?? data
        let root = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        return try JSONDecoder().decode(
            TilingSettings.self,
            from: JSONSerialization.data(
                withJSONObject: #require(root["settings"])
            )
        )
    }

    @Test("an unchanged Taskbar takes the solid bar and nothing else")
    func unchangedCrosses() throws {
        var solid = wearing(Taskbar621.look)
        let now = try crossed(solid)
        solid.kiwishelf.fillColor = "#2C2C2E"
        #expect(now == solid)
    }

    /// 6.2.1 derived Glass, and so the look, per screen.
    @Test("no screen changes what the look took from Glass")
    func everyScreenMatches() {
        for size in [
            CGSize(width: 1512, height: 982),
            CGSize(width: 3440, height: 1440),
            CGSize(width: 1080, height: 1920),
        ] {
            let glass = LookCatalog.defaultLook(sizes: [size]).style
            let other = LookCatalog.defaultLook(
                sizes: [CGSize(width: 1440, height: 900)]
            ).style
            for path in Taskbar621.fromGlass.keys {
                #expect(glass[path] == other[path], "\(size): \(path)")
            }
        }
    }

    @Test("a changed colour, opacity or shape keeps the user's bar")
    func changedStays() throws {
        let edits: [(String, (inout TilingSettings) -> Void)] = [
            ("opacity", { $0.kiwishelf.fillColor = "#2C2C2E80" }),
            ("colour", { $0.kiwishelf.fillColor = "#102030B3" }),
            ("ring", { $0.borderStyle.focusedColor = "#FF0000" }),
            ("thickness", { $0.kiwishelf.thickness = 50 }),
            ("gap", { $0.gapsGlobal.outer.top = 20 }),
            ("from Glass", { $0.kiwishelf.itemGap = 9 }),
        ]
        for (name, edit) in edits {
            var settings = wearing(Taskbar621.look)
            edit(&settings)
            let fill = settings.kiwishelf.fillColor
            #expect(
                try crossed(settings).kiwishelf.fillColor == fill,
                "\(name)"
            )
        }
    }

    /// Slate is a palette of its own, worn with any shape.
    @Test("Slate on another look stays translucent")
    func slateAloneStays() throws {
        var settings = TilingSettings()
        ColorPalette(name: "", colors: Taskbar621.look.colors)
            .apply(to: &settings)
        #expect(
            try crossed(settings).kiwishelf.fillColor == "#2C2C2EB3"
        )
    }

    @Test("the shared look and a saved copy cross with it")
    func looksCross() throws {
        var config = GuiConfig()
        config.look = LookBody(of: wearing(Taskbar621.look))
        let gui = try JSONDecoder().decode(
            GuiConfig.self,
            from: #require(
                ConfigMigration.migratingSolidTaskbar(
                    old(config, format: 29)
                )
            )
        )
        let path = "kiwishelf.fill_color"
        #expect(gui.look?.colors[path] == "#2C2C2E")

        var copy = Taskbar621.look
        copy.name = "Mine"
        var own = copy
        own.name = "Other"
        own.colors[path] = "#2C2C2E99"
        let looks = try JSONDecoder().decode(
            LookDocument.self,
            from: #require(
                ConfigMigration.migratingSolidTaskbar(
                    old(LookDocument(looks: [copy, own]), format: 6)
                )
            )
        )
        #expect(
            looks.looks.map { $0.colors[path] } == ["#2C2C2E", "#2C2C2E99"]
        )
        let export = try JSONDecoder().decode(
            LookExport.self,
            from: #require(
                ConfigMigration.migratingSolidTaskbarExport(
                    old(LookExport(look: copy), format: 6)
                )
            )
        )
        #expect(export.look.colors[path] == "#2C2C2E")

        let bundle = SetupBundle(
            writtenBy: "6.2.1",
            config: config,
            profiles: [profile(wearing(Taskbar621.look))],
            palettes: [],
            looks: [copy]
        )
        let out = try #require(
            ConfigMigration.migrated(old(bundle, format: 62))
        )
        let text = String(decoding: out, as: UTF8.self)
        #expect(!text.contains("2C2C2EB3"))
    }

    /// Above its formats a translucent Taskbar is the user's own.
    @Test("the step stands down at the formats it introduced")
    func standsDown() throws {
        let data = try old(
            profile(wearing(Taskbar621.look)),
            format: 50
        )
        #expect(ConfigMigration.migratingSolidTaskbar(data) == nil)
    }
}
