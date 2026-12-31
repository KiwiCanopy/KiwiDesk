import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// The check and the failed check wear the macOS alert's layout
/// (#3937): no title-bar button, the window exactly as tall as its
/// content, and a plain button that reads on the white card.
/// `@MainActor` for `NSWindow` and the colour resolution: four
/// unshown windows and a handful of tokens.
@MainActor
@Suite("Update alert layout (#3937)", .serialized, .tags(.census))
struct UpdateAlertLayoutTests {
    private static func windows() -> [(String, NSWindow)] {
        _ = NSApplication.shared
        return [
            ("checking", UpdateCheckingWindowController {}.makeWindow()),
            (
                "failed",
                UpdateCheckFailedWindowController(
                    offline: true,
                    ok: {},
                    tryAgain: {}
                ).makeWindow()
            ),
        ]
    }

    @Test("an alert draws no title-bar button and still closes")
    func noTitleBarButtons() {
        for (name, window) in Self.windows() {
            for button in [
                NSWindow.ButtonType.closeButton, .miniaturizeButton,
                .zoomButton,
            ] {
                let drawn =
                    window.standardWindowButton(button).map { !$0.isHidden }
                    ?? false
                #expect(!drawn, "\(name) draws \(button)")
            }
            #expect(window.styleMask.contains(.closable), "\(name): ⌘W")
        }
    }

    /// The content starts at the window's top, so a title bar's
    /// height added back would leave a blank strip under it.
    @Test("an alert is as tall as its content")
    func fitsItsContent() throws {
        let windows = Self.windows()
        let checking = NSHostingView(rootView: UpdateCheckingView {})
        let failed = NSHostingView(
            rootView: UpdateCheckFailedView(
                offline: true,
                ok: {},
                tryAgain: {}
            )
        )
        for ((name, window), probe) in zip(
            windows,
            [checking.fittingSize, failed.fittingSize]
        ) {
            let size = try #require(window.contentView).frame.size
            #expect(size.width == UpdateWindowMetrics.alertWidth)
            #expect(abs(size.height - probe.height) <= 1, "\(name): \(size)")
        }
    }

    /// The hidden title bar still insets the content unless the
    /// window opts out, which pushes the last button off the bottom:
    /// the button's fill ends above a bare margin.
    @Test("an alert's last button clears the window's bottom")
    func lastButtonClearsTheBottom() throws {
        for (name, window) in Self.windows() {
            let view = try #require(window.contentView)
            view.layoutSubtreeIfNeeded()
            let rep = try #require(
                view.bitmapImageRepForCachingDisplay(in: view.bounds)
            )
            view.cacheDisplay(in: view.bounds, to: rep)
            let scale = CGFloat(rep.pixelsHigh) / view.bounds.height
            let x = rep.pixelsWide / 4
            let ground = try #require(rep.colorAt(x: x, y: 2))
            let last = (0..<rep.pixelsHigh).last {
                guard let pixel = rep.colorAt(x: x, y: $0) else {
                    return false
                }
                return abs(pixel.greenComponent - ground.greenComponent)
                    > 0.04
            }
            let bottom = CGFloat(rep.pixelsHigh - 1 - (try #require(last)))
            #expect(bottom / scale > 8, "\(name): \(bottom / scale) pt")
        }
    }

    /// The capsule is an exception ruled for these windows: one
    /// button in the check, two in the failed one and in the Space
    /// overview's permission card (#4528), by the bare name
    /// so an `.init(` spelling counts too.
    @Test("only the ruled alerts take the alert button")
    func styleStaysInTheAlerts() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var uses: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root)
        where file.lastPathComponent != "UpdateAlertButtonStyle.swift" {
            let count = try SourceScan.blankedSource(at: file)
                .matches(of: /\bUpdateAlertButtonStyle\b/).count
            if count > 0 { uses[file.lastPathComponent] = count }
        }
        #expect(
            uses == [
                "UpdateCheckingWindowController.swift": 1,
                "UpdateCheckFailedWindowController.swift": 2,
                "SpaceOverviewPermission.swift": 2,
            ]
        )
    }

    @Test("the plain button steps rest, hover, press; the accent one presses")
    func fillLadder() {
        func fills(_ prominent: Bool, _ pressed: Bool, _ hovered: Bool)
            -> [Color]
        {
            UpdateAlertButtonStyle.fills(
                prominent: prominent,
                pressed: pressed,
                hovered: hovered
            )
        }
        let rest = SettingsTheme.alertButton
        #expect(fills(false, false, false) == [rest])
        #expect(fills(false, false, true) == [rest, SettingsTheme.chipRest])
        #expect(fills(false, true, true) == [rest, SettingsTheme.chipHover])
        #expect(fills(false, true, false) == [rest, SettingsTheme.chipHover])
        #expect(fills(true, false, true) == [SettingsTheme.accent])
        #expect(fills(true, true, true) == [SettingsTheme.accentPressed])
    }
}
