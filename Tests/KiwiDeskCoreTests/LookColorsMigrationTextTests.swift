import Foundation
import Testing

@testable import KiwiDeskCore

/// `migratingLookColors` on a file's own text: what it leaves as it
/// stood, and where it stands down (#4090).
@Suite("Look colours migration text (#4090)")
struct LookColorsMigrationTextTests {
    typealias Fixture = LookColorsFixture
    typealias Shipped = Fixture.Shipped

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

    /// Each shipped look worn, and Clean Light on another shape.
    private func worn() -> [(Shipped, TilingSettings)] {
        var all = Fixture.shipped.map { ($0, Fixture.settled($0.was)) }
        for index in all.indices where all[index].0.was.name == "KiwiOS 09" {
            var other = all[index]
            other.1.kiwishelf.thickness = 50
            all.append(other)
        }
        return all
    }

    /// Read as text, since a rewritten file decodes the same. The
    /// spacing before each colon is one no encoder here writes.
    @Test("each value goes where it stands, the other bytes stay")
    func keepsTheUsersBytes() throws {
        for (look, settings) in worn() {
            var config = GuiConfig()
            config.look = LookBody(of: settings)
            let files = [
                (try old(profile(settings), format: 51), false),
                (try old(config, format: 31), true),
            ]
            for (data, flat) in files {
                let file = String(decoding: data, as: UTF8.self)
                    .replacingOccurrences(of: "\":", with: "\"  : ")
                var want = file
                for (path, was, now) in moved(look, settings) {
                    let leaf = String(path.split(separator: ".")[1])
                    let key = "\"\(flat ? path : leaf)\"  : "
                    #expect(
                        file.components(separatedBy: key + was).count == 2,
                        "\(look.was.name) \(key)"
                    )
                    want = want.replacingOccurrences(
                        of: key + was,
                        with: key + now
                    )
                }
                let out = try #require(
                    ConfigMigration.migratingLookColors(Data(file.utf8))
                )
                #expect(
                    String(decoding: out, as: UTF8.self) == want,
                    "\(look.was.name)"
                )
            }
        }
    }

    /// The paths `look` moves with both values as the file spells them.
    private func moved(
        _ look: Shipped,
        _ settings: TilingSettings
    ) -> [(path: String, was: String, now: String)] {
        var out: [(path: String, was: String, now: String)] = []
        for (path, hex) in look.now.colors {
            guard let was = look.was.colors[path], was != hex else {
                continue
            }
            out.append((path, "\"\(was)\"", "\"\(hex)\""))
        }
        if look.was.style != look.now.style {
            out.append((Fixture.fade, "50", "0"))
        }
        // Another shape in the same palette moves the ink alone.
        guard settings == Fixture.settled(look.was) else {
            return out.filter { $0.path == Fixture.ink }
        }
        return out
    }

    /// Above its formats the old values are the user's own.
    @Test(
        "a file already at the new formats stays",
        arguments: Fixture.shipped
    )
    func standsDown(_ look: Shipped) throws {
        let step = ConfigMigration.migratingLookColors
        let worn = Fixture.settled(look.was)
        var config = GuiConfig()
        config.look = LookBody(of: worn)
        let looks = LookDocument(looks: [look.was])
        let bundle = SetupBundle(
            writtenBy: "6.4.0",
            config: config,
            profiles: [profile(worn)],
            palettes: [],
            looks: [look.was]
        )
        #expect(step(try old(profile(worn), format: 52)) == nil)
        #expect(step(try old(config, format: 32)) == nil)
        #expect(step(try old(looks, format: 8)) == nil)
        #expect(step(try old(bundle, format: 65)) == nil)
        let export = try old(LookExport(look: look.was), format: 8)
        #expect(ConfigMigration.crossingLookExport(export, from: 8) == export)
    }

    /// A palette the user saved is theirs, as in #3409.
    @Test("the palette library is not rewritten")
    func savedPalettesStay() throws {
        let mine = ColorPalette(name: "Mine", colors: KiwiOS09630.look.colors)
        let data = try old(PaletteDocument(palettes: [mine]), format: 0)
        #expect(ConfigMigration.migratingLookColors(data) == nil)
    }
}
