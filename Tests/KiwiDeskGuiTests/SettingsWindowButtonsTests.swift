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
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        let toolbar = NSToolbar()
        toolbar.showsBaselineSeparator = false
        window.toolbar = toolbar
        window.toolbarStyle = .unified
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

    @Test("the shell clears the buttons")
    func shellClears() {
        let inset = SettingsShellWidth.sidebarInset
        #expect(inset + 76 >= SettingsWindowButtons.trailing)
        #expect(
            SettingsSidebar.buttonClearance > SettingsWindowButtons.bottom
        )
        #expect(
            SettingsHeaderBar.trafficLightInset
                > SettingsWindowButtons.trailing
        )
    }
}
