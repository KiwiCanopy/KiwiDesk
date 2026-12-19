import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The update takes the outline off KiwiOS 09 where it is worn
/// unchanged, and leaves a shelf the user changed and every saved
/// look (#4080).
@Suite("KiwiOS 09 border migration (#4080)")
struct KiwiOS09BorderMigrationTests {
    private let path = "kiwishelf.border"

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
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaceModes: [:],
            settings: settings
        )
    }

    /// `settings` as a profile 6.3.0 wrote leaves this step; the run
    /// through `migrated` is `LookColorsMigrationTests`'.
    private func crossed(_ settings: TilingSettings) throws -> TilingSettings {
        let data = try old(profile(settings), format: 50)
        let out = ConfigMigration.migratingKiwiOS09Border(data) ?? data
        return try JSONDecoder().decode(Profile.self, from: out).settings
    }

    private func crossedGui(_ config: GuiConfig) throws -> LookBody {
        let data = try old(config, format: 30)
        let out = ConfigMigration.migratingKiwiOS09Border(data) ?? data
        return try #require(
            JSONDecoder().decode(GuiConfig.self, from: out).look
        )
    }

    private var credited: ShelfLook {
        var look = KiwiOS09630.look
        look.name = "Dusk"
        look.author = "Anna"
        return look
    }

    @Test("an unchanged KiwiOS 09 loses its outline and nothing else")
    func unchangedCrosses() throws {
        var plain = wearing(KiwiOS09630.look)
        #expect(plain.kiwishelf.border)
        let now = try crossed(plain)
        plain.kiwishelf.border = false
        #expect(now == plain)
    }

    /// While the profile format is the one this step introduced, the
    /// frozen look is the shipped one but for the outline; a later
    /// bump skips the test, since the fixture is history from then on.
    @Test(
        "the frozen look is the shipped one, outlined",
        .enabled(
            if: Profile.currentFormat
                == ConfigMigration.kiwiOS09BorderProfileFormat
        )
    )
    func frozenIsShipped() throws {
        let shipped = try #require(
            LookCatalog.bundled(sizes: [CGSize(width: 1512, height: 982)])
                .first { $0.name == "KiwiOS 09" }
        )
        var style = shipped.style
        style[path] = .bool(true)
        #expect(style == KiwiOS09630.look.style)
        #expect(
            shipped.colors
                == ColorPaletteKeys.extract(
                    from: wearing(KiwiOS09630.look)
                )
        )
    }

    @Test("no screen changes what the look took from Glass")
    func everyScreenMatches() {
        let other = LookCatalog.defaultLook(
            sizes: [CGSize(width: 1440, height: 900)]
        ).style
        for size in [
            CGSize(width: 1512, height: 982),
            CGSize(width: 3440, height: 1440),
            CGSize(width: 1080, height: 1920),
        ] {
            let glass = LookCatalog.defaultLook(sizes: [size]).style
            for path in KiwiOS09630.fromGlass.keys {
                #expect(glass[path] == other[path], "\(size): \(path)")
            }
        }
    }

    @Test("a changed colour, shape or outline keeps the user's shelf")
    func changedStays() throws {
        let edits: [(String, (inout TilingSettings) -> Void)] = [
            ("border width", { $0.kiwishelf.borderWidth = 2 }),
            ("border colour", { $0.kiwishelf.borderColor = "#FF0000" }),
            ("ring", { $0.borderStyle.focusedColor = "#FF0000" }),
            ("thickness", { $0.kiwishelf.thickness = 30 }),
            ("gap", { $0.gapsGlobal.outer.top = 20 }),
            ("from Glass", { $0.kiwishelf.itemGap = 9 }),
        ]
        for (name, edit) in edits {
            var settings = wearing(KiwiOS09630.look)
            edit(&settings)
            #expect(try crossed(settings) == settings, "\(name)")
        }
    }

    @Test("the shared look crosses with it, a changed one stays")
    func sharedLookCrosses() throws {
        var config = GuiConfig()
        config.look = LookBody(of: wearing(KiwiOS09630.look))
        var want = try #require(config.look)
        want.style[path] = .bool(false)
        #expect(try crossedGui(config) == want)

        config.look?.style["kiwishelf.thickness"] = .number(30)
        #expect(try crossedGui(config) == config.look)
    }

    /// A pick that credits someone is that look, whatever it copies.
    @Test("a worn look that credits someone stays")
    func creditedStays() throws {
        var settings = TilingSettings()
        credited.pick(into: &settings)
        #expect(settings.lookOrigin != nil)
        #expect(try crossed(settings) == settings)

        var config = GuiConfig()
        config.look = LookBody(of: settings)
        #expect(try crossedGui(config) == config.look)
    }

    @Test("a backup's worn looks cross, its saved looks stay")
    func bundleCrosses() throws {
        var config = GuiConfig()
        config.look = LookBody(of: wearing(KiwiOS09630.look))
        var mine = KiwiOS09630.look
        mine.name = "Mine"
        let bundle = SetupBundle(
            writtenBy: "6.3.0",
            config: config,
            profiles: [profile(wearing(KiwiOS09630.look))],
            palettes: [],
            looks: [mine]
        )
        let out = try JSONDecoder().decode(
            SetupBundle.self,
            from: #require(
                ConfigMigration.migrated(old(bundle, format: 63))
            )
        )
        #expect(out.config?.look?.style[path] == .bool(false))
        #expect(
            out.profiles.map(\.settings.kiwishelf.border) == [false]
        )
        #expect(out.looks?.map { $0.style[path] } == [.bool(true)])
    }

    @Test("the look library is not rewritten")
    func savedLooksStay() throws {
        var mine = KiwiOS09630.look
        mine.name = "Mine"
        let data = try old(LookDocument(looks: [mine]), format: 0)
        #expect(ConfigMigration.migratingKiwiOS09Border(data) == nil)
    }

    /// Read as text, since a rewritten file decodes the same. The
    /// spacing before each colon is one no encoder here writes.
    @Test("the outline goes where it stands, the other bytes stay")
    func keepsTheUsersBytes() throws {
        let worn = wearing(KiwiOS09630.look)
        var config = GuiConfig()
        config.look = LookBody(of: worn)
        let files = [
            (try old(profile(worn), format: 50), "\"border\""),
            (try old(config, format: 30), "\"\(path)\""),
        ]
        for (data, key) in files {
            let file = String(decoding: data, as: UTF8.self)
                .replacingOccurrences(of: "\":", with: "\"  : ")
            #expect(file.components(separatedBy: "\(key)  : true").count == 2)
            let out = try #require(
                ConfigMigration.migratingKiwiOS09Border(Data(file.utf8))
            )
            #expect(
                String(decoding: out, as: UTF8.self)
                    == file.replacingOccurrences(
                        of: "\(key)  : true",
                        with: "\(key)  : false"
                    ),
                "\(key)"
            )
        }
    }

    /// Above its formats an outlined KiwiOS 09 is the user's own.
    @Test("the step stands down at the formats it introduced")
    func standsDown() throws {
        let step = ConfigMigration.migratingKiwiOS09Border
        let worn = wearing(KiwiOS09630.look)
        #expect(step(try old(profile(worn), format: 51)) == nil)
        var config = GuiConfig()
        config.look = LookBody(of: worn)
        #expect(step(try old(config, format: 31)) == nil)
        let bundle = SetupBundle(
            writtenBy: "6.4.0",
            config: config,
            profiles: [profile(worn)],
            palettes: []
        )
        #expect(step(try old(bundle, format: 64)) == nil)
    }
}
