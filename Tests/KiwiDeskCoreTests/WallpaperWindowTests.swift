import AppKit
import Testing

@testable import KiwiDeskCore

/// Which window the Space overview takes a screen's wallpaper from.
@Suite("A screen's wallpaper window (#4528)")
struct WallpaperWindowTests {
    private let desktop = Int(CGWindowLevelForKey(.desktopWindow))
    private let first = CGRect(x: 0, y: 0, width: 1728, height: 1117)
    private let second = CGRect(x: 1728, y: 0, width: 1920, height: 1080)

    private func info(
        _ id: CGWindowID,
        _ layer: Int,
        _ frame: CGRect,
        owner: String = "Hintergrundbild"
    ) -> [String: Any] {
        [
            kCGWindowNumber as String: id,
            kCGWindowLayer as String: layer,
            kCGWindowOwnerName as String: owner,
            kCGWindowBounds as String: frame.dictionaryRepresentation,
        ]
    }

    private func match(_ list: [[String: Any]], _ screen: CGRect) -> WindowID?
    {
        WallpaperWindow.match(in: list, filling: screen, below: desktop)
    }

    @Test("the highest window at the desktop's level, whatever its owner")
    func highest() {
        let list = [
            info(1, desktop - 2, first),
            info(2, desktop - 1, first, owner: "WindowManager"),
            info(3, desktop + 20, first, owner: "Finder"),
        ]
        #expect(match(list, first) == WindowID(2))
        #expect(match(list.reversed(), first) == WindowID(2))
        #expect(match([list[0], list[2]], first) == WindowID(1))
    }

    @Test("each screen has its own, and none is none")
    func screens() {
        let list = [
            info(1, desktop - 1, first), info(2, desktop - 1, second),
        ]
        #expect(match(list, first) == WindowID(1))
        #expect(match(list, second) == WindowID(2))
        #expect(match(list, first.insetBy(dx: 1, dy: 0)) == nil)
        #expect(match([], first) == nil)
    }
}
