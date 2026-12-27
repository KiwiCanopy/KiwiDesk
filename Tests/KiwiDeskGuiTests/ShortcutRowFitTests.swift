import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Shortcuts ▸ Built-in's cards fit the narrowest column in
/// every catalog, with the profile button drawn and with sides told
/// apart (#4152 ▸ lane 5b): a name wraps, so no row pushes its well
/// or its trash slot past the card.
///
/// Main-actor spend: the part's cards laid out twice per catalog,
/// with no wait in between.
@Suite("Shortcut rows fit the narrowest column (#4152)", .serialized)
@MainActor
struct ShortcutRowFitTests {
    private static var column: CGFloat {
        SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
    }

    /// Not macOS Desktops: a test core offers none, and its rows are
    /// the same `NavRow`.
    private static let parts: [ShortcutsPagePart] = [
        .showHide, .focus, .moveWindows, .layout, .sizeFloat, .pocket,
    ]

    @Test("every Built-in card fits with two profiles")
    func cardsFit() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = try Self.twoProfileModel()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        #expect(
            model.shortcutReachWidth(layer: KeyLayer.defaultName)
                == GestureRowColumns.reachIcon
        )
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            for sides in [false, true] {
                model.setAppWide { $0.modifierSides = sides }
                for part in Self.parts {
                    let width = Self.width(of: part, model)
                    #expect(width > 200, "\(code) \(part) drew nothing")
                    #expect(
                        width <= Self.column,
                        "\(code) \(part), sides \(sides): \(width)"
                    )
                }
            }
        }
    }

    /// A row keeps its button's slot without a key, so recording one
    /// never re-wraps its name.
    @Test("a row without a key holds the profile button's slot")
    func emptyRowHoldsTheSlot() {
        func width(_ reach: CGFloat?, drawn: Bool) -> CGFloat {
            NSHostingController(
                rootView: ShortcutReachSlot {
                    if drawn { Color.red.frame(width: 28, height: 20) }
                }
                .environment(\.shortcutReachWidth, reach)
            )
            .sizeThatFits(in: CGSize(width: 400, height: 100)).width
        }
        #expect(width(46, drawn: false) == 46)
        #expect(width(46, drawn: true) == 46)
        #expect(width(0, drawn: false) == 0)
        #expect(width(nil, drawn: true) == 28)
    }

    /// Off the page: the page's lazy stack would measure at what is
    /// scrolled in.
    private static func width(
        of part: ShortcutsPagePart,
        _ model: SettingsModel
    ) -> CGFloat {
        let section = ShortcutsSection(model: model)
        let layer = KeyLayer.defaultName
        let view = section.actionGroup(
            part,
            expander: .ofDraft(model, layer: layer)
        )
        .environment(\.keybindingLayerName, layer)
        .environment(\.keybindingReservesTrashSlot, true)
        .environment(
            \.shortcutReachWidth,
            model.shortcutReachWidth(layer: layer)
        )
        .recorderKeys(model)
        .environmentObject(RecorderCoordinator())
        .environmentObject(LocalizationManager.shared)
        return NSHostingController(rootView: view)
            .sizeThatFits(in: CGSize(width: column, height: 8000)).width
    }

    private static func twoProfileModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Workstation1"))
        try core.profiles.write(profile("Laptop-Home1"))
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
