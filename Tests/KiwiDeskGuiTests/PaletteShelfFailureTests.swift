import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A palette action or a look export that did nothing says why, and
/// a name popover stays open and says it itself (#4387).
@Suite("Palette shelf failures (#4387)")
@MainActor
struct PaletteShelfFailureTests {
    /// A shelf whose library holds "Mine", written by a newer build,
    /// so every write to it is refused.
    private func refusingShelf() throws -> PaletteShelf {
        let shelf = PaletteShelf(model: makeTestModel())
        #expect(shelf.saveFailure("Mine") == nil)
        let url = shelf.core.paletteLibrary.url
        var root = try #require(
            try JSONSerialization.jsonObject(
                with: Data(contentsOf: url)
            ) as? [String: Any]
        )
        root["format"] = PaletteDocument.currentFormat + 1
        try JSONSerialization.data(withJSONObject: root).write(to: url)
        return shelf
    }

    private func scratchFile(_ text: String) throws -> URL {
        let url = testTemporaryDirectory.appendingPathComponent(
            "kiwi-palette-\(UUID().uuidString).json"
        )
        try Data(text.utf8).write(to: url)
        return url
    }

    @Test("a refused save, rename and delete each say so")
    func refusedWrites() throws {
        let shelf = try refusingShelf()
        let said = PaletteFailures.library
        #expect(shelf.saveFailure("New") == said)
        #expect(shelf.renameFailure("New", from: "Mine") == said)
        #expect(shelf.deleteFailure("Mine") == said)
    }

    @Test("a write that went through says nothing")
    func allowedWrites() throws {
        let shelf = PaletteShelf(model: makeTestModel())
        #expect(shelf.saveFailure("Mine") == nil)
        #expect(shelf.renameFailure("Yours", from: "Mine") == nil)
        #expect(shelf.deleteFailure("Yours") == nil)
    }

    @Test("an import tells a stray file from a refusing library")
    func imports() throws {
        let stray = try scratchFile(#"{"hello": 1}"#)
        let real = try scratchFile(#"{"name": "Sent", "colors": {}}"#)
        defer {
            try? FileManager.default.removeItem(at: stray)
            try? FileManager.default.removeItem(at: real)
        }
        let open = PaletteShelf(model: makeTestModel())
        #expect(
            open.importFailure(from: stray) == PaletteFailures.notAPalette
        )
        #expect(open.importFailure(from: real) == nil)
        let refusing = try refusingShelf()
        #expect(
            refusing.importFailure(from: real) == PaletteFailures.library
        )
    }

    /// Exports onto a folder that does not exist.
    @Test("a failed export says so, for a palette and a look")
    func exports() throws {
        let model = makeTestModel()
        let gone =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-gone-\(UUID().uuidString)")
            .appendingPathComponent("out.json")
        let palette = try #require(model.core.bundledPalettes.first)
        #expect(
            PaletteShelf(model: model).exportFailure(palette, to: gone)
                == PaletteFailures.export
        )
        let look = try #require(model.core.bundledLooks.first)
        #expect(
            LooksShelf(model: model).exportFailure(
                look,
                to: gone,
                includingWallpaper: false
            ) == LookFailures.export
        )
    }

    /// A shelf outside a window drops `@State` writes, so the actions'
    /// half is read from source: each keeps its answer, a name popover
    /// closes only without one, and the shelf draws it.
    @Test("each action keeps its answer, and the shelf draws it")
    func actionsKeepTheAnswer() throws {
        let looks = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Looks"
            )
        func flat(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: looks.appendingPathComponent(file)
            ).filter { !$0.isWhitespace }
        }
        let actions = try flat("PaletteShelf+Actions.swift")
        for needle in [
            "failure=reasonguardletreasonelse{return}"
                + "AccessibilityNotification.Announcement(reason).post()",
            "note(saveFailure(name))iffailure==nil{saveRequest=nil}",
            "note(renameFailure(name,from:oldName))"
                + "guardfailure==nilelse{return}renameRequest=nil",
            "note(deleteFailure(name))",
            "note(exportFailure(palette,to:url))",
            "note(importFailure(from:url))",
        ] {
            #expect(actions.contains(needle), "\(needle)")
        }
        #expect(!actions.contains("try?"))
        let shelf = try flat("PaletteShelf.swift")
        for needle in [
            "ifletfailure,saveRequest==nil,renameRequest==nil"
                + "{Text(failure)",
            "failure=nilsaveRequest=NameEditRequest(",
            "failure=nilrenameRequest=NameEditRequest(",
        ] {
            #expect(shelf.contains(needle), "\(needle)")
        }
        #expect(
            try flat("PaletteShelf+Popovers.swift")
                .occurrences(of: "problem:{_infailure}") == 2
        )
        let look = try flat("LooksShelf+Actions.swift")
        #expect(look.contains("failure=exportFailure(look,to:url,"))
        #expect(!look.contains("try?"))
    }
}
