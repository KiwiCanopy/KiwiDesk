import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What VoiceOver gets from the layout cycle's drawn rows (#4304),
/// read off the nodes SwiftUI builds, as `KiwiHubSideRowNameTests`
/// does. Main-actor spend: one hosted list per test, well under a
/// second.
@Suite("layout cycle rows read their state (#4304)")
@MainActor
struct LayoutCycleRowStateTests {
    /// One drawn row's checkbox, as VoiceOver finds it.
    private struct Row {
        let isOn: Bool?
        let help: String?
        let isEnabled: Bool?
        let actions: [String]
    }

    /// Bounds a hang; a passing run leaves on the first look.
    private static let hangGuard: TimeInterval = 30

    /// The rows of a drawn list, top to bottom, read while their
    /// window lives. SwiftUI builds its nodes only for an assistive
    /// app, which the environment value stands in for.
    private func rows(_ model: SettingsModel) throws -> [Row] {
        let host = NSHostingView(
            rootView: LayoutCycleList(model: model)
                .frame(width: 480)
                .environment(\.accessibilityEnabled, true)
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.orderOut(nil) }
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let count = LayoutMode.allCases.count
        var boxes: [NSObject] = []
        let deadline = Date().addingTimeInterval(Self.hangGuard)
        while boxes.count != count, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            boxes = nodes(under: host).filter {
                ask($0, "accessibilityRole") as? String == "AXCheckBox"
            }
        }
        try #require(boxes.count == count)
        return boxes.map {
            Row(
                isOn: (ask($0, "accessibilityValue") as? NSNumber)?
                    .boolValue,
                help: ask($0, "accessibilityHelp") as? String,
                isEnabled: enabled($0),
                actions: (ask($0, "accessibilityCustomActions")
                    as? [NSAccessibilityCustomAction] ?? []).map(\.name)
            )
        }
    }

    /// The nodes answer the accessibility getters without adopting
    /// `NSAccessibilityProtocol`.
    private func ask(_ node: NSObject, _ getter: String) -> Any? {
        node.responds(to: NSSelectorFromString(getter))
            ? node.value(forKey: getter) : nil
    }

    /// Its getter is spelled `isAccessibilityEnabled`.
    private func enabled(_ node: NSObject) -> Bool? {
        node.responds(to: NSSelectorFromString("isAccessibilityEnabled"))
            ? node.value(forKey: "accessibilityEnabled") as? Bool : nil
    }

    private func nodes(under node: NSObject) -> [NSObject] {
        let children = ask(node, "accessibilityChildren") as? [NSObject]
        return (children ?? []).flatMap { [$0] + nodes(under: $0) }
    }

    private func makeModel() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(core: makeTestCore())
        model.guiManaged = true
        return model
    }

    /// At two layouts neither box can be unticked.
    @Test("a held layout reads dimmed and says why (#4304)")
    func heldRows() throws {
        let model = try makeModel()
        model.config.modeCycle = [.bsp, .stack]
        let drawn = try rows(model)
        #expect(
            drawn.map(\.isEnabled)
                == [false, false, true, true, true, true, true]
        )
        #expect(
            drawn.map { $0.help == LayoutCycleWords.minimum }
                == [true, true, false, false, false, false, false]
        )
        // Dimmed, it still moves in the cycle.
        #expect(
            drawn.first?.actions.contains(LayoutCycleWords.moveDown) == true
        )
        #expect(drawn.first?.isOn == true)
    }

    @Test("three layouts leave every row available")
    func freeRows() throws {
        let model = try makeModel()
        model.config.modeCycle = [.bsp, .stack, .floating]
        #expect(try rows(model).allSatisfy { $0.isEnabled == true })
    }
}
