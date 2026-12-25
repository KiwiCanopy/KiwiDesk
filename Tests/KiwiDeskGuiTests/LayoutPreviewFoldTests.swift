import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The live preview's fold (owner, 2026-12-25, #4152 ▸ lane 7): open
/// until the user shuts it, one choice for every layout, kept across
/// launches and never part of the draft; and a search hit on its own
/// title opens it.
@Suite("Layout preview fold (#4152)")
@MainActor
struct LayoutPreviewFoldTests {
    private static func squashed(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        ).filter { !$0.isWhitespace }
    }

    @Test("absent or of another type reads open, and shut is kept")
    func reads() {
        let defaults = makeScratchDefaults().defaults
        #expect(LayoutPreviewPreference.read(from: defaults))
        defaults.set("bogus", forKey: LayoutPreviewPreference.key)
        #expect(LayoutPreviewPreference.read(from: defaults))
        LayoutPreviewPreference.write(false, to: defaults)
        #expect(!LayoutPreviewPreference.read(from: defaults))
    }

    @Test("a fold reaches the next model and leaves the draft clean")
    func survivesAFreshModel() {
        let defaults = makeScratchDefaults().defaults
        let first = makeTestModel(defaults: defaults)
        #expect(first.layoutPreviewOpen)
        #expect(!first.isDirty)
        first.setLayoutPreviewOpen(false)
        #expect(!first.layoutPreviewOpen)
        #expect(!first.isDirty)
        #expect(!makeTestModel(defaults: defaults).layoutPreviewOpen)
        first.setLayoutPreviewOpen(true)
        #expect(makeTestModel(defaults: defaults).layoutPreviewOpen)
    }

    /// The writer above is reached: the drawer's binding calls it, and
    /// the drawer leads the card, ahead of the rows.
    @Test("the drawer writes through the model, first in the card")
    func wiring() throws {
        let panel = try Self.squashed(
            "Components/Layouts/LayoutPreviewPanel.swift"
        )
        #expect(
            panel.contains(
                "get:{model.layoutPreviewOpen},"
                    + "set:{model.setLayoutPreviewOpen($0)}"
            )
        )
        #expect(panel.contains("scrollHoisted:true"))
        // The slider's own landing: its drawer joins no register that
        // would miss it (`SettingsSearchDrawerAnchorTests`).
        #expect(
            panel.contains(
                ".searchAnchored(SettingsCatalog.layoutDefaults"
                    + ".livePreview.children.windowCount)"
            )
        )
        let card = try Self.squashed("Components/Layouts/LayoutCard.swift")
        #expect(
            card.contains(
                "{LayoutPreviewPanel(model:model,mode:mode)"
                    + "rows(LayoutDefaultsRowOrder.rows(for:mode))"
            )
        )
    }

    /// The only drawer a hit on its own title opens: the title names
    /// the picture inside. Every other drawer names a group of rows,
    /// and stays shut.
    @Test("only the live preview opens on its own title")
    func opensOnItsOwnTitle() {
        var opening: Set<String> = []
        func collect(_ container: Any) {
            for child in Mirror(reflecting: container).children {
                guard let drawer = child.value as? AnySettingsDrawer
                else { continue }
                let id = drawer.control.id
                if drawer.shouldExpand(revealing: id) { opening.insert(id) }
                collect(drawer.childContainer)
            }
        }
        for destination in SettingsDestination.allCases {
            collect(SettingsCatalog.container(of: destination))
        }
        let preview = SettingsCatalog.layoutDefaults.livePreview
        #expect(opening == [preview.control.id])
        #expect(
            preview.shouldExpand(revealing: preview.children.windowCount.id)
        )
        #expect(!preview.shouldExpand(revealing: nil))
    }

    @Test("a disclosure opens on its drawer's own answer")
    func disclosureAsksTheDrawer() throws {
        let drawer = try Self.squashed(
            "Components/Common/SettingsDisclosure.swift"
        )
        #expect(
            drawer.contains("guarddrawer.shouldExpand(revealing:target)")
        )
    }

    @Test("the count is held inside each layout's own range")
    func countIsClampedAtTheReader() {
        let model = makeTestModel()
        model.nav.layoutPreviewWindows =
            LayoutSchematic.windowCountRange.upperBound + 5
        for mode in LayoutMode.placementTabs {
            #expect(
                LayoutPreviewPanel(model: model, mode: mode).shownWindows
                    == LayoutSchematic.windowCountRange(for: mode).upperBound
            )
        }
    }

    @Test("leaving the page resets the count")
    func leavingResetsTheCount() throws {
        let view = try Self.squashed("SettingsView.swift")
        #expect(
            view.contains(
                "ifold==.layoutDefaults{model.nav.layoutPreviewWindows="
                    + "LayoutSchematic.defaultWindowCount}"
            )
        )
    }

    /// The words left the drawing, so the page sets them: each layout
    /// hands out its own sentence.
    @Test("every layout hands its sentence to the page")
    func everyLayoutHasACaption() throws {
        LocalizationManager.shared.select("en")
        var seen: Set<String> = []
        for mode in LayoutMode.allCases {
            let caption = LayoutSchematicView(
                mode: mode,
                settings: TilingSettings(),
                windows: LayoutSchematic.defaultWindowCount,
                scale: .panel
            ).caption
            #expect(!caption.isEmpty, "\(mode)")
            #expect(seen.insert(caption).inserted, "\(mode)")
        }
        let panel = try Self.squashed(
            "Components/Layouts/LayoutPreviewPanel.swift"
        )
        #expect(panel.contains("Text(drawing.caption)"))
    }
}
