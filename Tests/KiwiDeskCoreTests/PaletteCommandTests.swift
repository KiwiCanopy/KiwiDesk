import Foundation
import Testing

@testable import KiwiDeskCore

/// The `palette.*` verbs (#4361): an apply is live only, a save
/// never overwrites, and each write tells an open Settings window.
@Suite("Palette commands (#4361)")
@MainActor
struct PaletteCommandTests {
    private func run(
        _ core: KiwiCore,
        _ command: String,
        _ args: String...
    ) -> CommandResponse {
        core.execute(command, args: args.map { .string($0) })
    }

    private func scratch(_ name: String = UUID().uuidString) -> URL {
        testTemporaryDirectory.appendingPathComponent("\(name).json")
    }

    /// A bundled palette the live colours do not wear.
    private func unworn(_ core: KiwiCore) throws -> ColorPalette {
        try #require(
            core.bundledPalettes.first {
                !$0.isApplied(to: core.tiler.settings)
            }
        )
    }

    private func worn(_ core: KiwiCore) -> [String] {
        guard
            case .array(let rows)? = run(core, "palette.list")
                .data?.objectValue?["palettes"]
        else { return [] }
        return rows.filter { $0.objectValue?["worn"] == .string("applied") }
            .compactMap { $0.objectValue?["name"]?.stringValue }
    }

    @Test("an apply paints the colours, writes no file, keeps the look")
    func applies() throws {
        let core = try KeepFixture.core()
        let palette = try unworn(core)
        core.tiler.settings.lookWallpaper = .all("a.png")
        var credited = try #require(core.bundledLooks.first)
        credited.author = "Anna"
        core.tiler.settings.lookOrigin = credited
        let origin = core.tiler.settings.lookOrigin
        var expected = core.tiler.settings
        palette.apply(to: &expected)
        let profile = core.configDirectory
            .appendingPathComponent("profiles/Work.json")
        let stored = try Data(contentsOf: profile)
        #expect(!worn(core).contains(palette.name))
        #expect(run(core, "palette.apply", palette.name).isSuccess)
        #expect(core.tiler.settings == expected)
        #expect(core.tiler.settings.lookOrigin == origin)
        #expect(try Data(contentsOf: profile) == stored)
        #expect(worn(core).contains(palette.name))
    }

    @Test("the list names every palette, bundled first")
    func lists() throws {
        let core = makeTestCore()
        _ = try core.savePalette(named: "Mine", from: TilingSettings())
        guard
            case .array(let rows)? = run(core, "palette.list")
                .data?.objectValue?["palettes"]
        else {
            Issue.record("no list")
            return
        }
        #expect(
            rows.compactMap { $0.objectValue?["name"]?.stringValue }
                == core.allPalettes.map(\.name)
        )
        #expect(rows.first?.objectValue?["bundled"] == .bool(true))
        #expect(rows.last?.objectValue?["bundled"] == .bool(false))
    }

    @Test("a save files the live colours and never overwrites")
    func saves() throws {
        let core = makeTestCore()
        var told = 0
        core.settingsLink.onPalettesChanged = { told += 1 }
        core.tiler.settings.kiwishelf.fillColor = "#123456"
        #expect(run(core, "palette.save", " Mine ").isSuccess)
        let saved = core.userPalettes
        #expect(saved.map(\.name) == ["Mine"])
        #expect(
            saved.first?.colors
                == ColorPaletteKeys.extract(from: core.tiler.settings)
        )
        core.tiler.settings.kiwishelf.fillColor = "#654321"
        #expect(
            run(core, "palette.save", "Mine").error
                == "a palette named Mine exists"
        )
        let bundled = try #require(core.bundledPalettes.first).name
        #expect(
            run(core, "palette.save", bundled).error
                == "a bundled palette is named \(bundled)"
        )
        #expect(core.userPalettes == saved)
        #expect(told == 1)
    }

    @Test("a rename and a delete reach saved palettes alone")
    func renamesAndDeletes() throws {
        let core = makeTestCore()
        for name in ["Mine", "Other"] {
            _ = try core.savePalette(named: name, from: TilingSettings())
        }
        var told = 0
        core.settingsLink.onPalettesChanged = { told += 1 }
        let bundled = try #require(core.bundledPalettes.first).name
        #expect(
            run(core, "palette.rename", "Mine", "Other").error
                == "a palette named Other exists"
        )
        #expect(
            run(core, "palette.rename", bundled, "New").error
                == "a bundled palette cannot be renamed"
        )
        #expect(
            run(core, "palette.delete", bundled).error
                == "a bundled palette cannot be deleted"
        )
        #expect(
            run(core, "palette.delete", "Gone").error
                == "unknown palette: Gone"
        )
        #expect(told == 0)
        #expect(run(core, "palette.rename", "Mine", "Yours").isSuccess)
        #expect(core.userPalettes.map(\.name) == ["Yours", "Other"])
        #expect(run(core, "palette.delete", "Yours").isSuccess)
        #expect(core.userPalettes.map(\.name) == ["Other"])
        #expect(told == 2)
    }

    @Test("a file goes out and comes back under a free name")
    func files() throws {
        let core = makeTestCore()
        let saved = try core.savePalette(
            named: "Mine",
            from: TilingSettings()
        )
        var told = 0
        core.settingsLink.onPalettesChanged = { told += 1 }
        let url = scratch()
        #expect(
            run(core, "palette.export", "Mine", url.path).data
                == .object(["path": .string(url.path)])
        )
        #expect(told == 0)
        #expect(
            run(core, "palette.import", url.path).data
                == .object(["palette": .string("Mine 2")])
        )
        #expect(core.userPalettes.last?.colors == saved.colors)
        #expect(told == 1)
        try Data("[]".utf8).write(to: url)
        #expect(
            run(core, "palette.import", url.path).error
                == "the file is not a KiwiDesk palette"
        )
        #expect(told == 1)
    }

    @Test("a palette file with no name takes the file's")
    func namelessImport() throws {
        let core = makeTestCore()
        let stem = "dusk-\(UUID().uuidString)"
        let url = scratch(stem)
        try core.exportPalette(ColorPalette(name: " ", colors: [:]), to: url)
        #expect(try core.importPalette(from: url).name == stem)
    }

    @Test("an unreadable library is said, not read as an unknown name")
    func unreadableLibrary() throws {
        let core = makeTestCore()
        try Data(#"{"format": 999, "palettes": []}"#.utf8)
            .write(to: core.paletteLibrary.url)
        #expect(
            run(core, "palette.apply", "Mine").error
                == "the palette library cannot be read"
        )
    }
}
