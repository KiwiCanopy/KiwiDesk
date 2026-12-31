import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

@Suite("The Space overview's panels and readings (#4528)")
@MainActor
struct SpaceOverviewControllerTests {
    @Test("one panel takes the keys, no panel is opaque")
    func panels() {
        let picture = SpaceOverviewPanel(.zero)
        let keys = SpaceOverviewKeyPanel(.zero)
        #expect(!picture.canBecomeKey)
        #expect(keys.canBecomeKey)
        for panel in [picture, keys] {
            #expect(!panel.isOpaque)
            #expect(panel.styleMask.contains(.nonactivatingPanel))
            #expect(panel.identifier == nil)
        }
        #expect(picture.level == BarPanel.aboveLevel)
        #expect(keys.level.rawValue > picture.level.rawValue)
    }

    @Test("each event reads the desk again, a changed screen closes")
    func hearing() {
        for event in KiwiNotification.allCases {
            let hearing = SpaceOverviewController.hearing(event)
            switch event {
            case .layerChange: #expect(hearing == .ignore)
            case .monitorChange: #expect(hearing == .close)
            default: #expect(hearing == .read, "\(event.rawValue)")
            }
        }
    }

    @Test("without the permission the card stands in, asking once")
    func permission() {
        let card = SpaceOverviewPermission(core: makeTestCore())
        var asked = 0
        var settings = 0
        var granted = 0
        card.defaults = makeScratchDefaults()
        card.access = ScreenCaptureAccess(
            isGranted: { false },
            request: { false }
        )
        card.openSettings = { settings += 1 }
        card.access.request = {
            asked += 1
            return false
        }
        card.allow()
        #expect(card.hasAsked)
        #expect((asked, settings) == (1, 0))
        card.allow()
        #expect((asked, settings) == (1, 1))
        card.access.isGranted = { true }
        card.present { granted += 1 }
        #expect(card.window?.title == SpaceOverviewPermissionView.title)
        card.allow()
        #expect(granted == 1)
        #expect(card.window == nil)
    }

    @Test("Core's hooks reach it, each wired once")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        func source(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(name)
            )
        }
        let own = try source("AppDelegate+SpaceOverview.swift")
        #expect(own.contains("core.onRetile ="))
        #expect(own.contains("sleepWake.onScreensRest ="))
        #expect(own.contains("overview?.closeAtOnce()"))
        let shared = try source("AppDelegate+SettingsReaders.swift")
        #expect(shared.contains("spaceOverview?.desktopsRead()"))
        #expect(shared.contains("spaceOverview?.settingsChanged()"))
        #expect(
            try source("AppDelegate.swift").contains("wireSpaceOverview()")
        )
    }

    /// The first act of a close, so no picture is taken after it.
    @Test("a close stops the pictures before the panels go")
    func stopsFirst() throws {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/SpaceOverview/"
                    + "SpaceOverviewController+Closing.swift"
            )
        let source = try SourceScan.strippedSource(at: file)
        let stop = try #require(source.range(of: "pictures.want([])"))
        let out = try #require(source.range(of: "orderOut(nil)"))
        #expect(stop.lowerBound < out.lowerBound)
    }
}
