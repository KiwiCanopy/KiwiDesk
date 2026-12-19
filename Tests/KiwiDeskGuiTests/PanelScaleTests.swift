import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// KiwiHub's entrance draws the whole panel smaller and moves
/// nothing inside it: its list stands where it opened from the
/// first frame (#3203). Holds the main actor for under a second,
/// the length of two entrances.
@Suite("Key panel entrance scale (#3203)")
@MainActor
struct PanelScaleTests {
    private static let animation = PanelScale.key

    /// KiwiHub's Windows side over more rows than it shows, with
    /// `selection` selected, in a window nobody sees.
    private func hub(
        selection: Int,
        presence: PanelPresence
    ) -> (NSWindow, NSView) {
        let model = JumpModel(
            snapshot: JumpSnapshot(
                entries: (1...40).map {
                    JumpListTests.row(UInt32($0), "App \($0)")
                },
                here: nil,
                hereIcon: nil
            ),
            icons: [:],
            rowCap: JumpPanelController.rowCap,
            room: JumpPanelController.room(
                visible: CGRect(x: 0, y: 0, width: 1440, height: 900),
                area: CGRect(x: 0, y: 0, width: 1440, height: 900)
            )
        )
        for _ in 0..<selection {
            model.handle(.step(1), repeated: false)
        }
        let host = NSHostingView(
            rootView: LocaleScopedRoot {
                JumpPanelView(
                    model: model,
                    presence: presence,
                    width: JumpPanelView.width
                )
                .environment(\.kiwiDeskReduceMotion, true)
            }
            .environmentObject(LocalizationManager.shared)
        )
        host.sizingOptions = JumpPanelController.hostingSizing
        let window = NSPanel(
            contentRect: CGRect(
                origin: CGPoint(x: -9000, y: -9000),
                size: host.fittingSize
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        return (window, host)
    }

    private func scroll(in view: NSView) -> NSScrollView? {
        if let found = view as? NSScrollView,
            let document = found.documentView,
            document.frame.height > found.contentView.bounds.height + 1
        {
            return found
        }
        for child in view.subviews {
            if let found = scroll(in: child) { return found }
        }
        return nil
    }

    @Test(
        "the list stands still while the panel grows in",
        arguments: [0, 30]
    )
    func listStandsStill(selection: Int) throws {
        LocalizationManager.shared.select("en")
        let presence = PanelPresence(reduceMotion: false)
        let (window, host) = hub(selection: selection, presence: presence)
        presence.enter(host)
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        // One turn, for the opening reveal `onAppear` makes.
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        let list = try #require(scroll(in: host))
        let opened = list.contentView.bounds.origin.y
        var seen: Set<CGFloat> = [opened]
        for _ in 0..<40 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            seen.insert(list.contentView.bounds.origin.y)
        }
        #expect(seen == [opened])
        // The reveal scrolled to the selection, so this is no list
        // that never moves.
        #expect((opened > 0) == (selection > 0))
    }

    @Test("the entrance scales about the content's centre")
    func growsFromTheCentre() throws {
        let view = NSView(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        view.wantsLayer = true
        PanelPresence(reduceMotion: false).enter(view)
        let layer = try #require(view.layer)
        let spring = try #require(
            layer.animation(forKey: Self.animation) as? CABasicAnimation
        )
        #expect(spring.keyPath == "transform")
        let from = try #require(
            (spring.fromValue as? NSValue)?.caTransform3DValue
        )
        let to = try #require((spring.toValue as? NSValue)?.caTransform3DValue)
        #expect(from.m11 == PanelScale.small)
        #expect(from.m22 == PanelScale.small)
        #expect(CATransform3DIsIdentity(to))
        // The centre, off the layer's anchor, stays where it is.
        let centre = CGPoint(
            x: 200 * (0.5 - layer.anchorPoint.x),
            y: 100 * (0.5 - layer.anchorPoint.y)
        )
        #expect(abs(centre.x * from.m11 + from.m41 - centre.x) < 0.001)
        #expect(abs(centre.y * from.m22 + from.m42 - centre.y) < 0.001)
        // Nothing stays behind once the spring lands.
        #expect(CATransform3DIsIdentity(layer.transform))
        #expect(spring.isRemovedOnCompletion)
    }

    @Test("leaving shrinks the panel, and Reduce Motion scales nothing")
    func leavesSmaller() throws {
        for reduceMotion in [false, true] {
            let presence = PanelPresence(reduceMotion: reduceMotion)
            let panel = NSPanel(
                contentRect: CGRect(
                    x: -9000,
                    y: -9000,
                    width: 200,
                    height: 100
                ),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isReleasedWhenClosed = false
            let view = try #require(panel.contentView)
            presence.enter(view)
            #expect(
                (view.layer?.animation(forKey: Self.animation) == nil)
                    == reduceMotion
            )
            view.wantsLayer = true
            presence.fadeOut(panel, holdUnseen: 0) { _ in false }
            let leave =
                view.layer?.animation(forKey: Self.animation)
                as? CABasicAnimation
            #expect((leave == nil) == reduceMotion)
            let to = (leave?.toValue as? NSValue)?.caTransform3DValue
            #expect(to?.m11 == (reduceMotion ? nil : PanelScale.small))
            guard let leave, let to, let layer = view.layer else { continue }
            // About the centre too, and held until the order-out.
            let centre = 200 * (0.5 - layer.anchorPoint.x)
            #expect(abs(centre * to.m11 + to.m41 - centre) < 0.001)
            #expect(leave.fillMode == .forwards)
            #expect(!leave.isRemovedOnCompletion)
        }
    }

    @Test("KiwiHub enters through the layer, ahead of its window")
    func controllerEnters() throws {
        let jump = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Sources/KiwiDesk/Jump")
        func read(_ name: String) throws -> String {
            SourceScan.stripComments(
                try String(
                    contentsOf: jump.appendingPathComponent(name),
                    encoding: .utf8
                )
            )
            .filter { !$0.isWhitespace }
        }
        let controller = try read("JumpPanelController.swift")
        let enter = try #require(
            controller.range(of: "presence.enter(hosting)")
        )
        let present = try #require(
            controller.range(of: "arrive(panel,model,presence)")
        )
        #expect(enter.lowerBound < present.lowerBound)
        // The scale is about the centre of the opening size.
        let size = try #require(
            controller.range(of: "panel.setContentSize(hosting.fittingSize)")
        )
        #expect(size.lowerBound < enter.lowerBound)
        let view = try read("JumpPanelView.swift")
        #expect(view.contains(".panelContentFade(presence)"))
        #expect(!view.contains("scaleEffect"))
    }
}
