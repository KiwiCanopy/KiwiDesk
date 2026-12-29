import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An app row is one line at the ordinary page width in every
/// catalog, and a narrow card drops every action under its name
/// (#4152 ▸ owner, 2026-12-25).
///
/// Main-actor spend: one mounted card per catalog and mode, each
/// settled by a bounded run-loop spin.
@Suite("An app card is one line where it fits (#4152)", .serialized)
@MainActor
struct AppRowOneLineTests {
    private static let layer = KeyLayer.defaultName
    /// Advanced's page beside its sidebar in the window's first size;
    /// Simple's is wider.
    private static var ordinary: CGFloat {
        SettingsShellWidth.column(
            window: SettingsWindowController.firstRunWidth,
            simple: false
        ) - LegacyScrollerGutter.width - SettingsMetrics.paneInset * 2
    }
    private static var narrow: CGFloat {
        SettingsShellWidth.narrowestColumn - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
    }

    private static let bindings = AppShortcutAction.allCases.map {
        KeyBinding(
            combo: "ctrl+alt+cmd+shift+\($0 == .gather ? "g" : "h")",
            lua: KeybindingCatalog.appCommand("com.example.x", action: $0),
            kind: .application,
            label: "Visual Studio Code"
        )
    }

    @Test("one line at the ordinary width in every language")
    func ordinaryIsOneLine() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = try Self.model()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            for reach in [true, false] {
                // One card, narrow first: one line is also the
                // unmeasured state, so a card that stopped reading its
                // width would keep its two.
                let heights = Self.heights(
                    [Self.narrow, Self.ordinary, 2000],
                    model,
                    reach: reach
                )
                let (two, got, wide) = (heights[0], heights[1], heights[2])
                #expect(wide > 60, "\(code) drew nothing")
                #expect(two > wide, "\(code), reach \(reach): not read")
                #expect(got == wide, "\(code), reach \(reach): two lines")
            }
        }
    }

    @Test("a narrow card puts every action under its name")
    func narrowIsTwoLines() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("de")
        let model = try Self.model()
        let heights = Self.heights([2000, Self.narrow], model, reach: true)
        let (one, two) = (heights[0], heights[1])
        // Every row grows, not only the one that needs it.
        #expect(two - one > 12 * CGFloat(Self.bindings.count))
    }

    @Test("the card decides from its widest name, action and key well")
    func decision() {
        LocalizationManager.shared.select("en")
        let fit = AppRowFit(name: 100, action: 80)
        let need = fit.need(trailing: 200)
        #expect(fit.nameColumn(in: need, trailing: 200) == 100)
        #expect(fit.nameColumn(in: need - 1, trailing: 200) == nil)
        #expect(fit.nameColumn(in: need, trailing: 201) == nil)
        #expect(fit.nameColumn(in: nil, trailing: nil) == 100)
        let widest = AppRowFit(
            names: ["Mail", "Visual Studio Code"],
            actions: ["Open", "Gather Windows"]
        )
        #expect(
            widest
                == AppRowFit(
                    names: ["Visual Studio Code"],
                    actions: ["Gather Windows"]
                )
        )
    }

    /// Short of the drawn row, the card would keep one line and cut
    /// its widest name.
    @Test("the counted row covers the drawn one")
    func needCoversTheRow() throws {
        LocalizationManager.shared.select("en")
        let model = try Self.model()
        let group = Self.group(model, reach: true)
        func ideal(_ view: some View) -> CGFloat {
            NSHostingController(
                rootView: Self.dressed(view.fixedSize(), model, reach: true)
            )
            .sizeThatFits(in: CGSize(width: 2000, height: 400)).width
        }
        for binding in Self.bindings {
            let fit = AppRowFit(
                names: [ApplicationsGroup.appName(binding)],
                actions: [
                    ApplicationsGroup.actionLabel(
                        ApplicationsGroup.action(binding)
                    )
                ]
            )
            let row = ideal(
                group.row(.constant(binding), column: fit.name)
            )
            let right = ideal(group.rightHalf(.constant(binding)))
            let need = fit.need(trailing: right)
            #expect(right > 100, "the right half drew nothing")
            #expect(row <= need && need - row < 8, "\(row) in \(need)")
        }
    }

    /// The menu's own width, or the last row would run past the card.
    @Test("the counted chrome covers the drawn action menu")
    func chromeCoversTheMenu() throws {
        LocalizationManager.shared.select("en")
        let model = try Self.model()
        let group = Self.group(model, reach: true)
        for binding in Self.bindings {
            let drawn = NSHostingController(
                rootView: group.actionMenu(.constant(binding))
            )
            .sizeThatFits(in: CGSize(width: 900, height: 100)).width
            let counted = AppRowFit(
                names: [],
                actions: [
                    ApplicationsGroup.actionLabel(
                        ApplicationsGroup.action(binding)
                    )
                ]
            ).action
            #expect(drawn > 40, "the menu drew nothing")
            #expect(drawn <= counted && counted - drawn < 8, "\(drawn)")
        }
    }

    private static func group(
        _ model: SettingsModel,
        reach: Bool
    ) -> ApplicationsGroup {
        ApplicationsGroup(
            model: model,
            bindings: Binding(
                get: { model.config.layers[0].bindings },
                set: { model.config.layers[0].bindings = $0 }
            ),
            expander: .ofDraft(model, layer: layer),
            drawsReach: reach
        )
    }

    private static func dressed(
        _ view: some View,
        _ model: SettingsModel,
        reach: Bool
    ) -> some View {
        view
            .environment(\.keybindingLayerName, layer)
            .environment(\.recorderMarksOnDemand, true)
            .environment(
                \.shortcutReachWidth,
                reach ? model.shortcutReachWidth(layer: layer) : nil
            )
            .recorderKeys(model)
            .environmentObject(RecorderCoordinator())
            .environmentObject(LocalizationManager.shared)
    }

    /// One card's height at each width in turn, once it has read it.
    private static func heights(
        _ widths: [CGFloat],
        _ model: SettingsModel,
        reach: Bool
    ) -> [CGFloat] {
        func card(_ width: CGFloat) -> some View {
            dressed(group(model, reach: reach), model, reach: reach)
                .frame(width: width)
                // Its own height: the card fills any height offered.
                .fixedSize(horizontal: false, vertical: true)
        }
        let host = NSHostingController(rootView: card(widths[0]))
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.setContentSize(NSSize(width: 2000, height: 2000))
        window.isReleasedWhenClosed = false
        defer { window.close() }
        return widths.map { width in
            host.rootView = card(width)
            var last: CGFloat = -1
            for pass in 0..<20 {
                host.view.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                let now = host.sizeThatFits(
                    in: CGSize(width: width, height: 8000)
                ).height
                if now == last, pass >= 4 { break }
                last = now
            }
            return last
        }
    }

    private static func model() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [KeyLayer(name: layer, bindings: bindings)]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work"))
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private static func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }
}
