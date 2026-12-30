import Foundation
import Testing

@testable import KiwiDeskCore

/// `look.rename`, `look.export` and `look.import` (#4361): each goes
/// through My looks' own door, and a picture moves only where the
/// call asks.
@Suite("Look file commands (#4361)")
@MainActor
struct LookFileCommandTests {
    private func run(
        _ core: KiwiCore,
        _ command: String,
        _ args: String...
    ) -> CommandResponse {
        core.execute(command, args: args.map { .string($0) })
    }

    private func scratch() -> URL {
        testTemporaryDirectory
            .appendingPathComponent("look-verb-\(UUID().uuidString).json")
    }

    /// A core whose saved look "Mine" carries one picture.
    private func pictured() throws -> KiwiCore {
        let core = makeTestCore()
        _ = try core.saveLook(named: "Mine", from: TilingSettings())
        let picture = try core.wallpaperLibrary.add(
            WallpaperLibraryTests.png()
        )
        try core.setLookWallpaper(.all(picture), of: "Mine")
        return core
    }

    @Test("a rename keeps the look and tells Settings once")
    func renames() throws {
        let core = makeTestCore()
        let look = try core.saveLook(named: "Mine", from: TilingSettings())
        var told = 0
        core.onLookLibraryChanged = { told += 1 }
        #expect(run(core, "look.rename", "Mine", " Yours ").isSuccess)
        #expect(core.userLooks.map(\.name) == ["Yours"])
        #expect(core.userLooks.first?.colors == look.colors)
        #expect(told == 1)
    }

    @Test("a rename refuses a taken, bundled, missing or unknown name")
    func renameRefuses() throws {
        let core = makeTestCore()
        for name in ["Mine", "Other"] {
            _ = try core.saveLook(named: name, from: TilingSettings())
        }
        var told = 0
        core.onLookLibraryChanged = { told += 1 }
        let bundled = LookCatalog.defaultName
        #expect(
            run(core, "look.rename", "Mine", "Other").error
                == "a look named Other exists"
        )
        #expect(
            run(core, "look.rename", "Mine", bundled).error
                == "a bundled look is named \(bundled)"
        )
        #expect(
            run(core, "look.rename", bundled, "New").error
                == "a bundled look cannot be renamed"
        )
        #expect(
            run(core, "look.rename", "Gone", "New").error
                == "unknown look: Gone"
        )
        #expect(
            run(core, "look.rename", "Mine").error
                == "expected a new look name"
        )
        #expect(core.userLooks.map(\.name) == ["Mine", "Other"])
        #expect(told == 0)
    }

    @Test("an export leaves the picture out unless the flag asks")
    func exportsThePictureOnDemand() throws {
        let core = try pictured()
        let url = scratch()
        let bare = run(core, "look.export", "Mine", url.path)
        #expect(
            bare.data
                == .object([
                    "path": .string(url.path),
                    "wallpaper": .string("left_out"),
                ])
        )
        #expect(!core.lookFileCarriesWallpaper(at: url))
        let full = run(
            core,
            "look.export",
            KiwiCore.includeWallpaperFlag,
            "Mine",
            url.path
        )
        #expect(full.data?.objectValue?["wallpaper"] == .string("included"))
        #expect(core.lookFileCarriesWallpaper(at: url))
        let plain = run(
            core,
            "look.export",
            LookCatalog.defaultName,
            url.path
        )
        #expect(plain.data?.objectValue?["wallpaper"] == .string("none"))
    }

    @Test("a picture that is not here is not reported as included")
    func missingPictureIsSaid() throws {
        let core = try pictured()
        let name = try #require(core.userLooks.first?.wallpaper?.names.first)
        let picture = core.wallpaperLibrary.url(of: name)
        let file = scratch().path
        func exported() -> JSONValue? {
            run(
                core,
                "look.export",
                "Mine",
                file,
                KiwiCore.includeWallpaperFlag
            ).data?.objectValue?["wallpaper"]
        }
        // Here, but not readable.
        try FileManager.default.setAttributes(
            [.posixPermissions: 0],
            ofItemAtPath: picture.path
        )
        #expect(exported() == .string("incomplete"))
        try FileManager.default.removeItem(at: picture)
        #expect(exported() == .string("incomplete"))
        // That file names a picture and carries none.
        for flags in [[], [KiwiCore.includeWallpaperFlag]] {
            let back = core.execute(
                "look.import",
                args: ([file] + flags).map { .string($0) }
            )
            #expect(back.data?.objectValue?["wallpaper"] == .string("none"))
        }
    }

    @Test("an import takes a free name, and the picture on demand")
    func imports() throws {
        let core = try pictured()
        let url = scratch()
        _ = run(
            core,
            "look.export",
            "Mine",
            url.path,
            KiwiCore.includeWallpaperFlag
        )
        // The imported picture has the same name as Mine's.
        core.tiler.settings.lookWallpaper = nil
        let worn = core.tiler.settings
        var told = 0
        core.onLookLibraryChanged = { told += 1 }
        let bare = run(core, "look.import", url.path)
        #expect(
            bare.data
                == .object([
                    "look": .string("Mine 2"),
                    "wallpaper": .string("left_out"),
                ])
        )
        let full = run(
            core,
            "look.import",
            url.path,
            KiwiCore.includeWallpaperFlag
        )
        #expect(full.data?.objectValue?["wallpaper"] == .string("included"))
        let looks = core.userLooks
        #expect(looks.map(\.name) == ["Mine", "Mine 2", "Mine 3"])
        #expect(looks.map { $0.wallpaper != nil } == [true, false, true])
        #expect(told == 2)
        // Nothing is worn by an import.
        #expect(core.tiler.settings == worn)
    }

    @Test("a file that is no look says why")
    func importRefuses() throws {
        let core = makeTestCore()
        let url = scratch()
        #expect(
            run(core, "look.import", url.path).error
                == "the file could not be read"
        )
        try Data("{}".utf8).write(to: url)
        #expect(
            run(core, "look.import", url.path).error
                == "the file is not a KiwiDesk look"
        )
        #expect(
            run(core, "look.import", "mine.json").error
                == "expected an absolute path: mine.json"
        )
        #expect(
            run(core, "look.export", "Mine", url.path).error
                == "unknown look: Mine"
        )
        #expect(core.userLooks.isEmpty)
    }

    /// A namespaced name in `cliOnly` is listed with its table and
    /// has no Lua function: a call answers the typo guard's `nil`.
    @Test("init.lua cannot import or export")
    func notFromLua() throws {
        let core = try pictured()
        let url = scratch()
        _ = run(core, "look.export", "Mine", url.path)
        core.loadConfig()
        let lua = try #require(core.lua)
        _ = lua.run("look.import('\(url.path)')")
        #expect(core.userLooks.map(\.name) == ["Mine"])
        _ = lua.run("look.rename('Mine', 'Yours')")
        #expect(core.userLooks.map(\.name) == ["Yours"])
        for name in [
            KiwiCore.exportLookCommand, KiwiCore.importLookCommand,
            KiwiCore.exportPaletteCommand, KiwiCore.importPaletteCommand,
        ] {
            let entry = try #require(APIReference.entry(named: name))
            #expect(entry.channel == .cli)
            #expect(APIReference.luaCall(for: entry) == nil)
        }
    }

    @Test("a verb that overwrites a file is destructive")
    func overwritesAreDestructive() {
        #expect(
            APIReference.destructive.isSuperset(of: [
                KiwiCore.exportLookCommand,
                KiwiCore.exportPaletteCommand, "palette.delete",
            ])
        )
    }
}
