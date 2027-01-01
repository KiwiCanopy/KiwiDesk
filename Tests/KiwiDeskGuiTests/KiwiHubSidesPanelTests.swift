import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// KiwiHub's panel, menu row and tour follow the sides that are on
/// (#4166). The value and the verbs are Core's
/// (`KiwiHubSidesTests`, `KiwiHubSideDoorTests`).
@Suite("KiwiHub shows the sides that are on (#4166)", .serialized)
@MainActor
struct KiwiHubSidesPanelTests {
    private static let two: [JumpScope] = [.spaces, .windows]

    private func panel() -> JumpPanelController {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        let controller = JumpPanelController(core: core)
        controller.reduceMotion = { true }
        controller.handBack.isAppActive = { false }
        controller.handBack.nextTurn = { $0() }
        controller.handBack.orderFrontKey = { $0.orderFrontRegardless() }
        return controller
    }

    private func turn(
        _ side: KiwiHubSide,
        on: Bool,
        in controller: JumpPanelController
    ) {
        let answer = controller.core.execute(
            "kiwihub.set_side",
            args: [.string(side.rawValue), .bool(on)]
        )
        #expect(answer.isSuccess)
        controller.sidesChanged()
    }

    @Test("⇥ steps the sides in their order and wraps")
    func stepping() {
        let three: [JumpScope] = [.view, .windows, .spaces]
        #expect(JumpScope.view.stepped(forward: true, in: three) == .windows)
        #expect(JumpScope.view.stepped(forward: false, in: three) == .spaces)
        #expect(JumpScope.spaces.stepped(forward: true, in: three) == .view)
        // Off: the first, whichever way.
        for forward in [true, false] {
            #expect(
                JumpScope.shortcuts.stepped(forward: forward, in: three)
                    == .view
            )
        }
        #expect(JumpScope.view.stepped(forward: true, in: [.view]) == .view)
    }

    @Test("an open overview reads the Space parts at once (#4460)")
    func openOverviewReadsTheParts() throws {
        let controller = panel()
        controller.after = { _, turn in turn() }
        controller.show(.spaces)
        defer { controller.panel?.orderOut(nil) }
        let model = try #require(controller.currentModel)
        let drawn = { model.desktops?.state.overview.spaceParts }
        #expect(drawn() == [.icon])
        controller.core.execute(
            "kiwihub.set_space_parts",
            args: [.string("layout")]
        )
        #expect(drawn() == [.icon])
        controller.spacePartsChanged()
        #expect(drawn() == [.layout])
    }

    @Test("an open panel reads the sides, and leaves one that went off")
    func openPanel() throws {
        let controller = panel()
        turn(.view, on: false, in: controller)
        controller.show(.windows)
        defer { controller.panel?.orderOut(nil) }
        let model = try #require(controller.currentModel)
        #expect(controller.isOpen)
        #expect(model.sides == [.windows, .shortcuts, .spaces])
        turn(.spaces, on: false, in: controller)
        #expect(model.sides == [.windows, .shortcuts])
        #expect(model.scope == .windows, "the shown side is still on")
        model.handle(.stepScope(forward: true), repeated: false)
        #expect(model.scope == .shortcuts)
        model.handle(.stepScope(forward: true), repeated: false)
        #expect(model.scope == .windows)
        turn(.windows, on: false, in: controller)
        #expect(model.sides == [.shortcuts])
        #expect(model.scope == .shortcuts)
    }

    @Test("a panel waiting for its turn to open follows the sides too")
    func arrivingPanel() throws {
        let controller = panel()
        var turns: [@MainActor () -> Void] = []
        controller.handBack.nextTurn = { turns.append($0) }
        controller.show(.windows)
        defer { controller.panel?.orderOut(nil) }
        let model = try #require(controller.currentModel)
        #expect(controller.isUp && !controller.isOpen)
        turn(.windows, on: false, in: controller)
        #expect(!model.sides.contains(.windows))
        #expect(model.scope == model.sides.first)
        #expect(!turns.isEmpty)
    }

    @Test("an open Shortcuts side reads its list again")
    func openShortcuts() throws {
        let controller = panel()
        controller.show(.shortcuts)
        defer { controller.panel?.orderOut(nil) }
        let model = try #require(controller.currentModel)
        var loads = 0
        model.shortcutsDoors.load = {
            loads += 1
            return nil
        }
        turn(.view, on: false, in: controller)
        #expect(loads == 1)
        #expect(model.scope == .shortcuts)
    }

    @Test("a panel on its way out changes nothing")
    func leavingPanel() throws {
        let controller = panel()
        controller.show(.windows)
        defer { controller.panel?.orderOut(nil) }
        let model = try #require(controller.currentModel)
        #expect(controller.isOpen)
        controller.close()
        #expect(!controller.isOpen)
        turn(.windows, on: false, in: controller)
        #expect(model.scope == .windows)
        #expect(model.sides == KiwiHubSides().shown)
    }

    @Test("the footer names the next side that is on")
    func footerNames() {
        LocalizationManager.shared.select("en")
        var footer = JumpFooter(scope: .windows, sides: Self.two)
        #expect(footer.hints.last == "⇥ \(JumpScope.spaces.title)")
        footer = JumpFooter(scope: .spaces, sides: Self.two)
        #expect(footer.sideHint([]) == "⇥ \(JumpScope.windows.title)")
    }

    @Test("one side on has no side hint, and Tab lights nothing")
    func oneSide() {
        LocalizationManager.shared.select("en")
        for scope in JumpScope.allCases {
            for naming in [false, true] {
                let all = JumpFooter(scope: scope, naming: naming)
                let one = JumpFooter(
                    scope: scope,
                    sides: [scope],
                    naming: naming
                )
                let dropped = all.hints.isEmpty ? 0 : 1
                #expect(one.hints == Array(all.hints.dropLast(dropped)))
                #expect(!one.tabLit)
                #expect(!one.lit.contains(one.hints.count))
            }
        }
    }

    @Test("⌘ held shows ⇥ with one side on only as the opener")
    func commandLine() throws {
        func caps(
            _ sides: [JumpScope],
            opener: String = "cmd+tab"
        ) throws -> [String] {
            let footer = JumpFooter(
                scope: .windows,
                sides: sides,
                modifiers: .command,
                lastAppCombo: KeyCombo.parse(opener),
                acts: JumpFooterActs(live: [], shows: false)
            )
            return try #require(footer.commandLine).map(\.text)
        }
        #expect(try caps(Self.two).contains("⇥"))
        // One side on: a key only as the opener, wherever that is.
        #expect(try caps([.windows]).contains("⇥"))
        #expect(try !caps([.windows], opener: "cmd+u").contains("⇥"))
    }

    @Test("the switch is drawn only where there is a side to go to")
    func switchDrawn() throws {
        let view = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/JumpPanelView.swift"
                )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(
            view.contains(
                "ifmodel.sides.count>1{JumpScopeSwitch(model:model)}"
            )
        )
    }

    // MARK: - The tour

    @Test("the keys step names the sides that are on, in order")
    func tourKeys() throws {
        LocalizationManager.shared.select("en")
        let layer = KeyLayer(
            name: KeyLayer.defaultName,
            bindings: KiwiHubSide.allCases.enumerated().map {
                KeyBinding(
                    combo: "ctrl+alt+\($0.offset + 1)",
                    lua: $0.element.lua
                )
            }
        )
        let row = try #require(
            OnboardingKeys.kiwiHubFamily(layer: layer, sides: Self.two)
        )
        #expect(
            row.label.hasSuffix(
                LocalizedList.join(Self.two.map(\.title))
            )
        )
        #expect(OnboardingKeys.kiwiHubFamily(layer: layer, sides: []) == nil)
        #expect(OnboardingGestures.gateway(layer, [.shortcuts]) != nil)
        #expect(OnboardingGestures.gateway(layer, Self.two) == nil)
    }

    @Test("the Spaces side gesture is not taught while it is off")
    func tourGesture() {
        // Bound as up, the way the row reads it (#4528).
        let swipe = GestureKey(.swipe3, [.control, .option])
        var bound = GestureSeeds.seeds(on: .standard)
        bound[swipe] = .split([
            .up: LuaAction(lua: KiwiHubSide.spaces.lua, kind: .navigation)
        ])
        func ids(_ sides: [KiwiHubSide]) -> [String] {
            OnboardingGestures.families(
                bindings: bound,
                screens: 1,
                layer: nil,
                sides: sides
            ).map(\.id)
        }
        let all = ids(KiwiHubSide.allCases)
        #expect(all.contains("desktops"))
        #expect(ids([.windows]) == all.filter { $0 != "desktops" })
    }

    @Test("the tour reads the sides, the ⌘⇥ question the Windows side")
    func tourWiring() throws {
        func flat(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/KiwiDesk/\(name).swift")
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let tour = try flat("AppDelegate+Onboarding")
        #expect(
            tour.components(separatedBy: "sides:core.kiwiHubSides").count == 4
        )
        let switcher = try flat("AppDelegate+OnboardingSwitcher")
        #expect(
            switcher.contains(
                "core.switcherChord!=nil"
                    + "&&core.kiwiHubSides.contains(.windows)"
            )
        )
        #expect(
            switcher.components(separatedBy: "offersSwitcher").count == 4
        )
    }
}
