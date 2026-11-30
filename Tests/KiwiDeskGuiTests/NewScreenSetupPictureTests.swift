import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The window's cards land inside the picture (#3648): the Screens
/// arrangement's bare layout carries no content size, so the window
/// centres on the cards' own bounding box.
@MainActor
@Suite("New Screen Setup picture geometry (#3648)")
struct NewScreenSetupPictureTests {
    private func display(_ id: UInt32, _ frame: CGRect) -> Display {
        Display(id: DisplayID(id), name: "D\(id)", frame: frame)
    }

    @Test(
        "every card lies inside the canvas",
        arguments: [
            // A laptop beside a 6K screen, then under a 2560 one.
            [
                CGRect(x: 0, y: 0, width: 1512, height: 982),
                CGRect(x: 1512, y: 0, width: 3008, height: 1692),
            ],
            [
                CGRect(x: 0, y: -982, width: 1512, height: 982),
                CGRect(x: 0, y: 0, width: 2560, height: 1440),
            ],
        ]
    )
    func cardsFit(frames: [CGRect]) {
        let canvas = CGSize(width: 492, height: NewScreenSetupPicture.height)
        let displays = frames.enumerated().map {
            display(UInt32($0.offset + 1), $0.element)
        }
        let cards = NewScreenSetupPicture.cards(
            displays,
            mainID: displays.first?.id,
            in: canvas
        )
        #expect(cards.count == displays.count)
        let bounds = CGRect(origin: .zero, size: canvas).insetBy(
            dx: -0.5,
            dy: -0.5
        )
        for card in cards {
            #expect(bounds.contains(card.rect), "\(card.rect)")
        }
        // Centred on both axes, whichever one the box fills.
        let box = cards.dropFirst().reduce(cards[0].rect) {
            $0.union($1.rect)
        }
        #expect(abs(box.midX - canvas.width / 2) < 0.5, "\(box)")
        #expect(abs(box.midY - canvas.height / 2) < 0.5, "\(box)")
    }
}
