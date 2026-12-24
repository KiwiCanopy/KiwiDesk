import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// A View-side chip stands at its text's height whatever height
/// it is offered: its line is a horizontal scroller, which offers
/// its content the panel's leftover height.
@Suite("KiwiHub chip height")
@MainActor
struct ViewChipHeightTests {
    private static let offered = CGSize(width: 1000, height: 600)

    private func chip(showsNumber: Bool) -> ViewChip {
        ViewChip(
            face: ViewChip.Face(
                ViewPickList.Item(
                    pick: .profile("Laptop"),
                    name: "Laptop",
                    isCurrent: true
                ),
                on: .profile,
                number: 1
            ),
            number: 1,
            isSelected: true,
            isLifted: false,
            isDimmed: false,
            showsNumber: showsNumber,
            onActivate: {},
            onHover: {},
            onHoverEnd: {}
        )
    }

    private func width(temporary: Bool) -> CGFloat {
        let lineup = DesktopOverview.Lineup(
            name: "Temp",
            spaces: ["5"],
            isTemporary: temporary
        )
        let chip = ViewChip(
            face: ViewChip.Face(lineup, number: nil),
            number: nil,
            isSelected: false,
            isLifted: false,
            isDimmed: false,
            showsNumber: false,
            onActivate: {},
            onHover: {},
            onHoverEnd: {}
        )
        return NSHostingController(rootView: chip)
            .sizeThatFits(in: Self.offered).width
    }

    @Test("a temporary lineup's chip draws its hourglass")
    func temporaryIsMarked() {
        let plain = width(temporary: false)
        #expect(plain > 0 && width(temporary: true) > plain)
    }

    private func height(_ view: some View) -> CGFloat {
        NSHostingController(rootView: view)
            .sizeThatFits(in: Self.offered).height
    }

    @Test("a chip keeps its text's height, number shown or not")
    func chipHugsItsText() {
        for shows in [false, true] {
            let height = height(chip(showsNumber: shows))
            #expect(height > 0 && height < 30, "\(shows): \(height) pt")
        }
    }
}
