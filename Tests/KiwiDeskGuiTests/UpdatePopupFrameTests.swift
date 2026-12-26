import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk

/// Where the update popup hangs (#4305).
@Suite("Update popup frame (#4305)")
struct UpdatePopupFrameTests {
    private let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)

    private func frame(x: CGFloat, height: CGFloat = 300) -> NSRect {
        UpdatePopupFrame.frame(
            under: NSRect(x: x, y: 876, width: 24, height: 24),
            height: height,
            screen: screen
        )
    }

    @Test("it hangs centred under the icon")
    func centred() {
        let popup = frame(x: 700)
        #expect(popup.midX == 712)
        #expect(popup.maxY < 876)
        #expect(popup.width == UpdatePopupFrame.width)
    }

    @Test("an icon near an edge keeps the popup on its screen")
    func clamped() {
        #expect(frame(x: 1410).maxX < screen.maxX)
        #expect(frame(x: 2).minX > screen.minX)
    }

    @Test("the height stops at the ruled most, then at the screen")
    func heightStops() {
        #expect(
            frame(x: 700, height: 2000).height == UpdatePopupFrame.maxHeight
        )
        let short = UpdatePopupFrame.frame(
            under: NSRect(x: 700, y: 376, width: 24, height: 24),
            height: 2000,
            screen: NSRect(x: 0, y: 0, width: 1440, height: 400)
        )
        #expect(short.minY > 0)
        #expect(short.maxY < 376)
    }

    @Test("an icon on no screen has no place")
    func offScreen() {
        let screens = [
            screen, NSRect(x: 1440, y: 0, width: 1000, height: 900),
        ]
        func place(_ rect: NSRect) -> NSRect? {
            UpdatePopupFrame.screen(of: rect, among: screens)
        }
        let size = NSSize(width: 24, height: 24)
        #expect(
            place(NSRect(origin: NSPoint(x: 1500, y: 870), size: size))
                == screens[1]
        )
        #expect(
            place(NSRect(origin: NSPoint(x: -5000, y: 870), size: size))
                == nil
        )
        #expect(
            place(NSRect(origin: NSPoint(x: 700, y: 905), size: size)) == nil
        )
        #expect(place(NSRect(x: 700, y: 870, width: 0, height: 24)) == nil)
    }
}
