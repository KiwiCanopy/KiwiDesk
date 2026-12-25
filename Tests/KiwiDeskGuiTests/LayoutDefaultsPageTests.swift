import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// How the Layout Defaults page is put together (#4152 ▸ lane 7): the
/// picked layout first, what holds for every layout after it, and the
/// words that point from one to the other.
@Suite("Layout Defaults page (#4152)")
@MainActor
struct LayoutDefaultsPageTests {
    private static func squashed(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        ).filter { !$0.isWhitespace }
    }

    /// The strip and its card are one page item and one landing, so a
    /// hit on a layout scrolls the strip in with it.
    @Test("the picked layout leads and lands as one item")
    func order() throws {
        let page = try Self.squashed("Sections/LayoutDefaultsSection.swift")
        #expect(
            page.contains(
                "SettingsPageColumn{pickedLayouteveryLayout"
                    + "MaximizeCard(model:model)}"
            )
        )
        #expect(
            page.contains(
                "LayoutStrip(model:model,selection:selected)"
                    + "LayoutCard(model:model,mode:selected.wrappedValue)"
                    + ".id(selected.wrappedValue)}"
                    + ".hoistsNestedRevealAnchors()"
            )
        )
        let card = try Self.squashed("Components/Layouts/LayoutCard.swift")
        #expect(card.contains("landsOnItem:true"))
        let section = try Self.squashed(
            "Components/Common/SettingsSection.swift"
        )
        #expect(
            section.contains(
                "ifletcontrol,landsOnItem{core.preference("
                    + "key:HoistedRevealAnchorsKey.self,value:[control])"
            )
        )
    }

    @Test("the dependent rows draw in a well, greyed by their own gate")
    func wells() throws {
        let card = try Self.squashed("Components/Layouts/LayoutCard.swift")
        #expect(
            card.contains("ForEach(SettingWells.groups(keys),id:\\.head.id)")
        )
        #expect(
            card.contains(
                "DependentWell(greyed:gates.inertReason(for:first)!=nil,"
                    + "help:help(for:first))"
            )
        )
    }

    /// Both auto limits' captions, which one builder links.
    @Test("an auto limit's words place their link")
    func minSizeLink() {
        let slot = CrossReferenceRow.linkSlot
        #expect(LayoutHelp.gridAutoSizeProse.contains(slot))
        #expect(LayoutHelp.trackAutoLimitProse.contains(slot))
    }

    /// Only a Space standing on the layout counts: values kept for a
    /// layout it left wait.
    @Test("the foot counts the Spaces that hold their own values")
    func ownValues() {
        var config = GuiConfig()
        let own = SpaceID("own")
        let bare = SpaceID("bare")
        let left = SpaceID("left")
        config.spaces = [own, bare, left]
        config.spaceModes = [own: .stack, bare: .stack, left: .bsp]
        config.settings.stack.override[own, default: .init()].masterCount = 2
        config.settings.stack.override[left, default: .init()].masterCount = 2
        #expect(LayoutUsage.overriding(.stack, in: config) == [own])
        #expect(LayoutUsage.overriding(.bsp, in: config).isEmpty)
    }

    @Test("Per layout lists the strip's order, then the rest")
    func perLayoutOrder() {
        let all = MinWindowSizes.Layout.allCases
        #expect(Set(MinSizeText.layouts) == Set(all))
        #expect(MinSizeText.layouts.count == all.count)
        let strip = LayoutMode.placementTabs
        let picked = MinSizeText.layouts.map(\.mode).filter(strip.contains)
        #expect(!picked.isEmpty)
        #expect(picked == strip.filter(picked.contains))
        #expect(
            MinSizeText.layouts.prefix(picked.count).map(\.mode) == picked
        )
    }
}
