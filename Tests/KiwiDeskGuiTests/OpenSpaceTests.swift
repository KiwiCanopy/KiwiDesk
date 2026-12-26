import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Space whose settings stand open under its row (#4152): one at
/// a time, following a rename, gone with its Space.
@Suite("Open Space settings (#4152)", .serialized)
@MainActor
struct OpenSpaceTests {
    @Test("one Space is open, and its own button closes it")
    func oneSpace() {
        let model = LineupFixture.model()
        model.toggleSpaceSettings("1", true)
        #expect(model.nav.openSpace == "1")
        model.toggleSpaceSettings("2", true)
        #expect(model.nav.openSpace == "2")
        model.toggleSpaceSettings("2", true)
        #expect(model.nav.openSpace == nil)
    }

    @Test("a rename keeps it open, another Space's leaves it alone")
    func renameKeepsItOpen() {
        let model = LineupFixture.model()
        model.toggleSpaceSettings("1", true)
        #expect(model.renameSpace(from: "1", to: "mail"))
        #expect(model.nav.openSpace == "mail")
        #expect(model.renameSpace(from: "2", to: "code"))
        #expect(model.nav.openSpace == "mail")
        // A refused name moves nothing.
        #expect(!model.renameSpace(from: "mail", to: "code"))
        #expect(model.nav.openSpace == "mail")
    }

    /// A name still in its field lands as the settings open or close,
    /// under the Space's new name.
    @Test("a rename the toggle commits keeps its Space")
    func toggleCommitsARename() {
        var model = LineupFixture.model()
        var pending: (from: SpaceID, to: SpaceID)?
        let field = NotificationCenter.default.addObserver(
            forName: .settingsCommitField,
            object: nil,
            queue: nil
        ) { _ in
            MainActor.assumeIsolated {
                guard let rename = pending else { return }
                pending = nil
                model.renameSpace(from: rename.from, to: rename.to)
            }
        }
        defer { NotificationCenter.default.removeObserver(field) }
        pending = ("1", "mail")
        #expect(model.toggleSpaceSettings("1", true) == "mail")
        #expect(model.nav.openSpace == "mail")
        // A model commits once per turn, so the close takes its own.
        model = LineupFixture.model()
        model.nav.openSpace = "1"
        pending = ("1", "post")
        #expect(model.toggleSpaceSettings("1", true) == "post")
        #expect(model.nav.openSpace == nil)
        #expect(model.openSpaceSettings("gone") == nil)
        #expect(model.nav.openSpace == nil)
    }

    /// The bar's Delete reaches a draft with unsaved edits, no reload.
    @Test("a Space deleted outside Settings closes")
    func outsideDeleteCloses() {
        let model = LineupFixture.model()
        model.config.spaces.append("4")
        model.toggleSpaceSettings("3", true)
        model.config.apply(.removeSpace("3"))
        #expect(!model.config.spaces.contains("3"))
        #expect(model.nav.openSpace == nil)
    }

    /// Left behind, the next Space of that name would open by itself.
    @Test("the revert of an added Space closes it, another's does not")
    func revertCloses() throws {
        let model = LineupFixture.model()
        model.config.spaces += ["4", "5"]
        model.toggleSpaceSettings("4", true)
        let rows = SettingsDiffRowSource.rows(for: model)
        func row(_ space: String) throws -> SettingsDiffRow {
            try #require(
                rows.first {
                    $0.key == .spaces(.spaceList) && $0.instance == space
                }
            )
        }
        model.revert(try row("5"))
        #expect(!model.config.spaces.contains("5"))
        #expect(model.nav.openSpace == "4")
        model.revert(try row("4"))
        #expect(!model.config.spaces.contains("4"))
        #expect(model.nav.openSpace == nil)
    }

    @Test("a reload closes a Space the stored draft lacks")
    func reloadCloses() throws {
        let core = makeTestCore()
        core.onLog = { _ in }
        var config = GuiConfig()
        config.spaces = ["1"]
        try core.guiConfigStore.save(config)
        let model = makeTestModel(core: core)
        model.reload()
        let kept = try #require(model.config.spaces.first)
        model.toggleSpaceSettings(kept, true)
        model.reload()
        #expect(model.nav.openSpace == kept)
        model.config.spaces.append("added")
        model.toggleSpaceSettings("added", true)
        model.reload()
        #expect(model.nav.openSpace == nil)
    }

    private func section(_ file: String, _ function: String) throws -> String {
        try SourceScan.functionBody(
            of: function,
            in: file,
            under: "Settings",
            root: "Sources/KiwiDesk"
        ).filter { !$0.isWhitespace }
    }

    /// The drag's midpoints read the rows' frames, which the open
    /// settings swell, so the order waits for the page to settle.
    @Test("a drag closes the settings with its order held still")
    func dragCloses() throws {
        let body = try section(
            "Sections/SpacesSection+Overrides.swift",
            "closeForDrag"
        )
        let steps = [
            "places.holding?.cancel()", "model.closeSpaceSettings()",
            "Task.sleep(", "reorder.resume(shiftedBy:(places",
        ]
        let places = steps.compactMap { body.range(of: $0)?.lowerBound }
        #expect(places.count == steps.count)
        #expect(places == places.sorted())
        let handle = try section(
            "Sections/SpacesSection+Drag.swift",
            "dragHandle"
        )
        #expect(
            handle.contains(
                "onLift:{guardmodel.nav.openSpace!=nilelse{return}"
                    + "model.commitFocusedField()reorder.pause()}"
            )
        )
        let gesture = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Common/"
                        + "ReorderHandle.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            gesture.contains(
                "ifreorder.dragged==nil{onLift()reorder.dragged=id"
                    + "reorder.dragOrder=order()"
            )
        )
        let page = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Sections/SpacesSection.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            page.contains(
                ".task(id:reorder.dragged){"
                    + "awaitcloseForDrag(of:reorder.dragged,proxy)}"
            )
        )
        #expect(
            page.contains(
                "ifmodel.nav.openSpace==space{spaceSettings(space)}"
            )
        )
    }

    @Test("a link from Simple opens the row and scrolls to it")
    func revealScrolls() throws {
        let body = try section("SettingsView+Reveal.swift", "apply")
        #expect(
            body.contains(
                "scroll=model.openSpaceSettings(space)"
                    + ".map(SpacesSection.anchor)"
                    + "??LiveOnlySpaceRow.anchor(space)"
            )
        )
    }
}
