import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What VoiceOver gets from the KiwiHub page's drawn rows (#4166),
/// read off the nodes SwiftUI builds rather than the source: a label
/// inside a combined row can lose to its neighbour's. Main-actor
/// spend: one hosted list and one Lua VM per test, well under a
/// second.
@Suite("KiwiHub page row names (#4166)")
@MainActor
struct KiwiHubSideRowNameTests {
    /// One drawn row's checkbox, as VoiceOver finds it.
    private struct Row {
        let name: String?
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
            rootView: KiwiHubSideList(model: model)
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
        let count = KiwiHubSide.allCases.count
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
                name: ask($0, "accessibilityLabel") as? String,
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

    /// Every side bound but Desktops.
    private func makeModel() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-hubrow-\(UUID().uuidString)")
        )
        let lua = try #require(LuaInterpreter())
        core.keys.lua = lua
        let keys = [
            ("j", KiwiHubSide.windows), ("k", .shortcuts), ("l", .view),
        ]
        core.applyStructuredKeybindings(
            layers: [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: keys.map {
                        KeyBinding(combo: "ctrl+alt+\($0.0)", lua: $0.1.lua)
                    }
                )
            ],
            profile: nil,
            lua: lua
        )
        let model = makeTestModel(core: core)
        model.guiManaged = true
        return model
    }

    @Test("a row says its side, its place and its shortcut")
    func rowNames() throws {
        let model = try makeModel()
        let keys = try [KiwiHubSide.windows, .shortcuts, .view].map {
            try #require(
                ShortcutsOpenBinding.openerChord(core: model.core, of: $0)
            ).spoken
        }
        #expect(Set(keys).count == 3)
        let count = KiwiHubSide.allCases.count
        #expect(
            try rows(model).prefix(4).map(\.name) == [
                "Windows, Position: 1 of \(count), \(keys[0])",
                "Shortcuts, Position: 2 of \(count), \(keys[1])",
                "View, Position: 3 of \(count), \(keys[2])",
                "Desktops, Position: 4 of \(count), "
                    + SimpleKiwiHubKeys.noKey,
            ]
        )
    }

    /// The greyed last side is the one a reader most needs named.
    @Test("the last side on reads dimmed, says why and keeps its name")
    func heldRow() throws {
        let model = try makeModel()
        for side in [KiwiHubSide.shortcuts, .view, .desktops] {
            model.setKiwiHubSide(side, on: false)
        }
        let drawn = try rows(model).prefix(4)
        #expect(
            drawn.map { $0.help == KiwiHubSideWords.minimum }
                == [true, false, false, false]
        )
        #expect(drawn.map(\.isEnabled) == [false, true, true, true])
        // Dimmed, it still moves in the ⇥ order.
        #expect(
            drawn.first?.actions.contains(LayoutCycleWords.moveDown) == true
        )
        #expect(drawn.first?.isOn == true)
        #expect(drawn.first?.name?.hasPrefix("Windows, Position: 1") == true)
    }

    /// Naming a control must not cost it what it announced before.
    @Test("a named row still says on or off")
    func rowValues() throws {
        let model = try makeModel()
        model.setKiwiHubSide(.view, on: false)
        let on = KiwiHubSide.allCases.map {
            $0 != .view && $0 != .clipboard
        }
        #expect(try rows(model).map(\.isOn) == on)
    }
}
