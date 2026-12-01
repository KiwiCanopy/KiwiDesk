import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A Look card window's title strip leads with its app's icon,
/// the title's line height, centred with the name; a narrow strip
/// keeps the icon alone, a window with no icon the name alone
/// (#3769 item 1).
@Suite("Look card title icon (#3769)")
@MainActor
struct LookCardTitleIconTests {
    @Test("icon and name, then the icon, then nothing")
    func thresholds() {
        let icon = NSImage(size: NSSize(width: 16, height: 16))
        let size: CGFloat = 10
        func shows(_ width: CGFloat, _ icon: NSImage?) -> [Bool] {
            let shown = LookCardWindow.titleShows(
                width: width,
                size: size,
                icon: icon
            )
            return [shown.icon, shown.name]
        }
        #expect(shows(56, icon) == [true, true])
        #expect(shows(55, icon) == [true, false])
        #expect(shows(22.5, icon) == [true, false])
        #expect(shows(22, icon) == [false, false])
        // No icon: today's rule, the name from three title sizes.
        #expect(shows(30, nil) == [false, true])
        #expect(shows(29, nil) == [false, false])
    }

    /// Core hands the bundle id over and the card draws its icon.
    @Test("the desk carries the bundle id and the card its icon")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        func squash(_ path: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(path)
            )
            .split(whereSeparator: \.isWhitespace).joined()
        }
        let desk = try squash(
            "Sources/KiwiDeskCore/App/KiwiCore+LookCardDesk.swift"
        )
        #expect(desk.contains("appName:$0.appName,bundleID:$0.appBundleID"))
        let scene = try squash(
            "Sources/KiwiDesk/LookPicker/LookCardScene.swift"
        )
        #expect(
            scene.contains(
                "icon:window.bundleID.map{"
                    + "AppIconCache.shared.icon(forBundleID:$0)}"
            )
        )
        #expect(scene.contains("ifshows.icon,leticon{Image(nsImage:icon)"))
    }
}
