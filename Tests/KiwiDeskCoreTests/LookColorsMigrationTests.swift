import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The update gives the unchanged wearers of Kiwi 11, KiwiOS 09,
/// Sakura and the Clean Light palette their new values, and leaves
/// what the user edited (#4090). The frozen looks of two earlier
/// steps run through `migrated`, which holds their wiring too.
@Suite("Look colours migration (#4090)")
struct LookColorsMigrationTests {
    typealias Fixture = LookColorsFixture
    typealias Shipped = Fixture.Shipped

    private static let fill = Fixture.fill
    private static let ink = Fixture.ink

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

    private func crossed(
        _ settings: TilingSettings,
        from format: Int = 50
    ) throws -> TilingSettings {
        let out = try #require(
            ConfigMigration.migrated(old(profile(settings), format: format))
        )
        return try JSONDecoder().decode(Profile.self, from: out).settings
    }

    private func crossedGui(
        _ settings: TilingSettings,
        from format: Int = 30
    ) throws -> LookBody {
        var config = GuiConfig()
        config.look = LookBody(of: settings)
        let out = try #require(
            ConfigMigration.migrated(old(config, format: format))
        )
        return try #require(
            JSONDecoder().decode(GuiConfig.self, from: out).look
        )
    }

    private func crossedSaved(
        _ look: ShelfLook,
        from format: Int = 7
    ) throws -> ShelfLook {
        let out = try #require(
            ConfigMigration.migrated(
                old(LookDocument(looks: [look]), format: format)
            )
        )
        return try #require(
            JSONDecoder().decode(LookDocument.self, from: out).looks.first
        )
    }

    private func crossedExport(
        _ look: ShelfLook,
        from format: Int = 7
    ) throws -> ShelfLook {
        try JSONDecoder().decode(
            LookExport.self,
            from: ConfigMigration.crossingLookExport(
                old(LookExport(look: look), format: format),
                from: format
            )
        ).look
    }

    /// While the profile format is the one this step introduced, what
    /// an unchanged wearer crosses to is the shipped look; a later
    /// bump skips the test.
    @Test(
        "an unchanged look crosses to the shipped one",
        .enabled(
            if: Profile.currentFormat
                == ConfigMigration.lookColorsProfileFormat
        ),
        arguments: Fixture.shipped
    )
    func crossesToShipped(_ look: Shipped) throws {
        let now = try #require(
            LookCatalog.bundled(sizes: [CGSize(width: 1512, height: 982)])
                .first { $0.name == look.was.name }
        )
        #expect(now.isApplied(to: try crossed(Fixture.wearing(look.was))))
        #expect(!now.isApplied(to: Fixture.settled(look.was)))
    }

    @Test(
        "settings and the shared look take the new values",
        arguments: Fixture.shipped
    )
    func wornCrosses(_ look: Shipped) throws {
        let want = Fixture.settled(look.now)
        #expect(try crossed(Fixture.wearing(look.was)) == want)
        #expect(
            try crossedGui(Fixture.wearing(look.was)) == LookBody(of: want)
        )
    }

    /// A `main` build has run #4080's step and stamped its formats.
    @Test(
        "a file the last step already stamped crosses",
        arguments: Fixture.shipped
    )
    func stampedCrosses(_ look: Shipped) throws {
        let want = Fixture.settled(look.now)
        let settings = Fixture.settled(look.was)
        #expect(try crossed(settings, from: 51) == want)
        #expect(try crossedGui(settings, from: 31) == LookBody(of: want))
    }

    @Test(
        "a saved copy and an exported file cross",
        arguments: Fixture.shipped
    )
    func copiesCross(_ look: Shipped) throws {
        var copy = look.was
        copy.name = "Mine"
        var want = look.now
        want.name = "Mine"
        #expect(try crossedSaved(copy) == want)
        #expect(try crossedExport(copy) == want)
    }

    @Test("6.2.1's Taskbar reaches the new fill in one update")
    func taskbarCrosses() throws {
        let look = Taskbar621.look
        let worn = try crossed(Fixture.wearing(look), from: 49)
        #expect(worn.kiwishelf.fillColor == "#000412")
        let shared = try crossedGui(Fixture.wearing(look), from: 29)
        #expect(shared.colors[Self.fill] == "#000412")
        #expect(
            try crossedSaved(look, from: 6).colors[Self.fill] == "#000412"
        )
        #expect(
            try crossedExport(look, from: 6).colors[Self.fill] == "#000412"
        )
    }

    /// A credited wearer keeps #4080's outline and takes the values;
    /// the look it credits stays as it was picked.
    @Test(
        "a worn look that credits someone crosses",
        arguments: Fixture.shipped
    )
    func creditedCrosses(_ look: Shipped) throws {
        var credited = look.was
        credited.name = "Dusk"
        credited.author = "Anna"
        var settings = TilingSettings()
        credited.pick(into: &settings)
        #expect(settings.lookOrigin != nil)
        var want = Fixture.wearing(look.now)
        want.lookOrigin = settings.lookOrigin
        #expect(try crossed(settings) == want)
        #expect(try crossedGui(settings) == LookBody(of: want))
    }

    /// An edited shape keeps the look's bar, while its colours are
    /// still the palette's, so Clean Light's ink moves.
    @Test("an edited look keeps its bar", arguments: Fixture.shipped)
    func editedStays(_ look: Shipped) throws {
        let colours: [(String, (inout TilingSettings) -> Void)] = [
            ("opacity", { $0.kiwishelf.fillColor = "#2C2C2E80" }),
            ("colour", { $0.kiwishelf.fillColor = "#102030" }),
            ("ring", { $0.borderStyle.focusedColor = "#FF0000" }),
        ]
        let shapes: [(String, (inout TilingSettings) -> Void)] = [
            ("thickness", { $0.kiwishelf.thickness = 50 }),
            ("gap", { $0.gapsGlobal.outer.top = 20 }),
            ("from Glass", { $0.kiwishelf.dimFactor = 0.7 }),
            ("outline", { $0.kiwishelf.border.toggle() }),
            ("fade", { $0.kiwishelf.fillFade = 20 }),
        ]
        for (name, edit) in colours + shapes {
            var settings = Fixture.settled(look.was)
            edit(&settings)
            var want = settings
            if shapes.contains(where: { $0.0 == name }),
                let ink = look.now.colors[Self.ink]
            {
                want.spaceBarStyle.focusedItemColor = ink
            }
            #expect(try crossed(settings, from: 51) == want, "\(name)")
            #expect(
                try crossedGui(settings, from: 31) == LookBody(of: want),
                "\(name)"
            )
        }
        var copy = look.was
        copy.style["kiwishelf.thickness"] = .number(50)
        var kept = copy
        if let ink = look.now.colors[Self.ink] { kept.colors[Self.ink] = ink }
        #expect(try crossedSaved(copy) == kept)
        #expect(try crossedExport(copy) == kept)
        copy.colors["kiwishelf.item_color"] = "#123456"
        #expect(try crossedSaved(copy) == copy)
        #expect(try crossedExport(copy) == copy)
    }

    /// A palette is worn with any shape: Clean Light's ink moves
    /// there, and a look's own bar does not.
    @Test("a palette on another look", arguments: Fixture.shipped)
    func paletteAlone(_ look: Shipped) throws {
        var settings = TilingSettings()
        ColorPalette(name: "", colors: look.was.colors)
            .apply(to: &settings)
        var want = settings
        if let ink = look.now.colors[Self.ink] {
            want.spaceBarStyle.focusedItemColor = ink
        }
        #expect(try crossed(settings) == want)
        #expect(try crossedGui(settings) == LookBody(of: want))
    }

    @Test("a backup's worn and saved looks cross", arguments: Fixture.shipped)
    func bundleCrosses(_ look: Shipped) throws {
        var config = GuiConfig()
        config.look = LookBody(of: Fixture.wearing(look.was))
        let palette = ColorPalette(name: "Mine", colors: look.was.colors)
        let bundle = SetupBundle(
            writtenBy: "6.3.0",
            config: config,
            profiles: [profile(Fixture.wearing(look.was))],
            palettes: [palette],
            looks: [look.was]
        )
        let out = try JSONDecoder().decode(
            SetupBundle.self,
            from: #require(
                ConfigMigration.migrated(old(bundle, format: 63))
            )
        )
        let want = Fixture.settled(look.now)
        #expect(out.config?.look == LookBody(of: want))
        #expect(out.profiles.map(\.settings) == [want])
        #expect(out.looks == [look.now])
        #expect(out.palettes == [palette])
    }

    /// Turned off by hand, an uncredited wearer's outline stores what
    /// #4080's step leaves, so the bar moves (design-decisions.md); a
    /// credited one's does not.
    @Test("an outline turned off by hand moves uncredited alone")
    func outlineOffByHand() throws {
        var settings = Fixture.wearing(KiwiOS09630.look)
        settings.kiwishelf.border = false
        #expect(try crossed(settings).kiwishelf.fillColor == "#F2F2F7")

        var credited = KiwiOS09630.look
        credited.author = "Anna"
        credited.pick(into: &settings)
        settings.kiwishelf.border = false
        #expect(try crossed(settings).kiwishelf.fillColor == "#F2F2F7B3")
    }
}
