import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Scrolling's column rows, their gates, the line under the fill
/// switch and the preview they draw (#4619).
@Suite("Scrolling column settings (#4619)")
@MainActor
struct ScrollColumnSettingsTests {
    private func schematic(
        anchor: ScrollingParams.Anchor = .follow,
        size: ScrollSize = .fraction(0.3),
        placement: SpawnPlacement = .afterFocused,
        fills: Bool = true,
        joins: Bool = false,
        windows: Int = 3
    ) -> ScrollingSchematic {
        ScrollingSchematic(
            orientation: .horizontal,
            anchor: anchor,
            slotSize: size,
            placement: placement,
            fillWhenAlone: fills,
            joinsFocused: joins,
            windows: windows,
            scale: .panel
        )
    }

    @Test("New window is idle only where no Space shares columns")
    func newWindowGate() {
        var settings = TilingSettings()
        let key = SettingKey.layout(.scrollingNewWindow)
        func reason() -> LayoutDefaultsGates.InertReason? {
            LayoutDefaultsGates(settings: settings).inertReason(for: key)
        }
        #expect(reason() == nil)
        settings.scrolling.sharedTracks = false
        #expect(reason() == .columnsUnshared)
        settings.scrolling.override["1"] = {
            var over = ScrollingOverride()
            over.sharedTracks = true
            return over
        }()
        #expect(reason() == nil)
    }

    @Test("A Space's own row follows that Space's switch")
    func spaceGate() {
        var settings = TilingSettings()
        settings.scrolling.override["1"] = {
            var over = ScrollingOverride()
            over.sharedTracks = false
            return over
        }()
        func reason(_ space: SpaceID) -> SpacesGates.InertReason? {
            SpacesGates(settings: settings, space: space, mode: .scrolling)
                .inertReason(for: .layout(.scrollingOverrideNewWindow))
        }
        #expect(reason("1") == .columnsUnshared)
        #expect(reason("2") == nil)
    }

    @Test("The line under the switch shows while it leaves rows short")
    func fillLine() {
        var params = ScrollingParams()
        for anchor in ScrollingParams.Anchor.allCases {
            params.anchor = anchor
            params.fillWhenAlone = true
            #expect(
                (LayoutHelp.fillScreenLimit(params) == nil)
                    == anchor.keepsRowOnScreen
            )
            params.fillWhenAlone = false
            #expect(LayoutHelp.fillScreenLimit(params) == nil)
        }
    }

    @Test("A short row stretches under Follow alone, to the edges")
    func previewFills() {
        let along: CGFloat = 300
        let filled = schematic()
        let m = filled.metrics(along: along)
        let row = CGFloat(3) * m.step - ScrollingSchematic.slotGap
        #expect(abs(row - m.screenLen) < 0.01)
        #expect(filled.fillsRow(along: along))
        #expect(filled.caption(along: along) != "")
        #expect(
            filled.caption(along: along)
                != schematic(fills: false).caption(along: along)
        )
        for other in [
            schematic(anchor: .center), schematic(fills: false),
            schematic(size: .fraction(0.9)), schematic(windows: 1),
        ] {
            #expect(!other.fillsRow(along: along))
        }
    }

    @Test(
        "One shared column fills under every anchor",
        arguments: ScrollingParams.Anchor.allCases
    )
    func previewFillsOneColumn(anchor: ScrollingParams.Anchor) {
        let one = schematic(anchor: anchor, joins: true, windows: 2)
        #expect(one.row.slots.count == 1)
        #expect(one.fillsRow(along: 300))
    }

    @Test("A change of direction names each side's own way")
    func readoutDirections() {
        var params = ScrollingParams()
        params.orientation = .horizontal
        let old = SettingsValueReadout.layoutNewWindow(params)
        params.orientation = .vertical
        let new = SettingsValueReadout.layoutNewWindow(params)
        #expect(old != new)
    }

    @Test("A new window in the focused column opens no slot of its own")
    func previewJoins() {
        let own = schematic(windows: 4)
        let joined = schematic(joins: true, windows: 4)
        #expect(own.row.slots.count == 4)
        #expect(joined.row.slots.count == 3)
        #expect(joined.row.incoming == 0)
        #expect(joined.drawsInsertionMark)
    }
}
