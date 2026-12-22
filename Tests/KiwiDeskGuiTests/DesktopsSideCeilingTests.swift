import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The Desktops side's two screen rows stand inside KiwiHub's one
/// ceiling (#1229, the 488 pt the ruling raised it to): the
/// RENDERED panel, field, footer and both rows of columns, measured
/// as AppKit sizes it.
@Suite("Desktops side height")
@MainActor
struct DesktopsSideCeilingTests {
    @Test("two screen rows of columns fit under the ceiling")
    func twoRowsFit() {
        LocalizationManager.shared.select("en")
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: JumpPanelController.rowCap,
            room: JumpPanelController.room(visible: visible, area: visible)
        )
        model.desktopsDoors.load = { DesktopsStateTests.overview() }
        model.setScope(.desktops)
        let view = JumpPanelView(
            model: model,
            presence: PanelPresence(reduceMotion: true),
            width: JumpPanelView.width
        )
        let host = NSHostingView(
            rootView: LocaleScopedRoot { view }
                .environmentObject(LocalizationManager.shared)
        )
        let height = host.fittingSize.height
        // Both rows stand whole: the cap the side is handed does not
        // cut them.
        let overview = DesktopsStateTests.overview()
        let side = DesktopsGeometry(
            overview: overview,
            width: JumpPanelView.width,
            cap: model.sheetCap,
            gutter: nil
        )
        let whole = DesktopsGeometry(
            overview: overview,
            width: JumpPanelView.width,
            cap: .infinity,
            gutter: nil
        )
        #expect(side.height == whole.height)
        #expect(
            height >= whole.height + JumpPanelView.fieldHeight,
            "\(height)"
        )
        // A growing side: down to 48 pt above the area (#3570).
        let room = JumpPanelController.room(visible: visible, area: visible)
        #expect(height <= room.height(.grows), "\(height)")
    }
}
