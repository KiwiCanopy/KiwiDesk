import AppKit
import Testing

@testable import KiwiDesk

/// The window's buttons sit where `SettingsWindowButtons` says, and
/// the shell clears them (#4152): the rail, Simple's title row and
/// the sidebar's top. Main-actor spend: one window, never shown.
@MainActor
@Suite("Settings window buttons")
struct SettingsWindowButtonsTests {
    /// The cluster AppKit draws for the Settings window's style,
    /// from the window's top-leading corner.
    private func cluster() throws -> CGRect {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
            styleMask: SettingsWindowController.styleMask,
            backing: .buffered,
            defer: false
        )
        SettingsWindowController.dressTitleBar(window)
        let height = try #require(window.contentView).frame.height
        var frame = CGRect.null
        for kind in [
            NSWindow.ButtonType.closeButton, .miniaturizeButton,
            .zoomButton,
        ] {
            let button = try #require(window.standardWindowButton(kind))
            let drawn = button.convert(button.bounds, to: nil)
            frame = frame.union(
                CGRect(
                    x: drawn.minX,
                    y: height - drawn.maxY,
                    width: drawn.width,
                    height: drawn.height
                )
            )
        }
        return frame
    }

    @Test("the constants are the cluster AppKit draws")
    func constantsMatchTheCluster() throws {
        let drawn = try cluster()
        #expect(drawn.minX == SettingsWindowButtons.inset.x)
        #expect(drawn.minY == SettingsWindowButtons.inset.y)
        #expect(drawn.width == SettingsWindowButtons.extent.width)
        #expect(drawn.height == SettingsWindowButtons.extent.height)
    }

    /// Measured in the window, where each view places its edge.
    @Test("the shell clears the buttons")
    func shellClears() {
        let inset = SettingsShellWidth.sidebarInset
        let buttons = SettingsWindowButtons.self
        #expect(inset + SettingsShellWidth.railWidth >= buttons.trailing)
        #expect(inset + SettingsSidebar.buttonClearance > buttons.bottom)
        #expect(
            SettingsHeaderBar.gutter + SettingsHeaderBar.trafficLightInset
                > buttons.trailing
        )
    }
}
