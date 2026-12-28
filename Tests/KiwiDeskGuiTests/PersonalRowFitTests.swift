import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Personal's app and Apple Shortcut rows, and the Pocket card's app
/// row, fit the narrowest column in every catalog (#4152 ▸ lane
/// 5c): an app card that is too narrow puts its actions under the
/// names, a name wraps, and the marks take room only while they draw.
/// `AppRowOneLineTests` owns the one line at the ordinary width.
///
/// Main-actor spend: four cards laid out twice per catalog, the app
/// card mounted and settled by a short run-loop spin.
@Suite("Personal rows fit the narrowest column (#4152)", .serialized)
@MainActor
struct PersonalRowFitTests {
    private static let layer = KeyLayer.defaultName
    private static var column: CGFloat {
        SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
    }

    private static let parts: [ShortcutsPagePart] = [
        .openApplications, .appleShortcuts, .pocket, .luaBindings,
    ]

    /// Every row holds a clash, so its ⚠ draws, and a sided chord.
    private static let chord = "lctrl+lalt+lcmd+lshift+h"

    private static let bindings: [KeyBinding] =
        AppShortcutAction.allCases.map {
            KeyBinding(
                combo: chord,
                lua: KeybindingCatalog.appCommand(
                    "com.example.long",
                    action: $0
                ),
                kind: .application,
                label: "Visual Studio Code Insiders"
            )
        } + [
            KeyBinding(
                combo: chord,
                lua: "KiwiDesk.reload_config(); KiwiDesk.focus(\"left\")",
                kind: .custom,
                desc: "Reload the config and go left"
            ),
            {
                var binding = AppleShortcutAction.binding(
                    "Turn the living room lights off and lock up"
                )
                binding.combo = chord
                return binding
            }(),
            {
                var binding = KeybindingCatalog.pocketAppBinding(
                    "com.example.long"
                )
                binding.combo = chord
                return binding
            }(),
        ]

    /// The card draws the Lua line from this width on, so its rows
    /// must fit in it with one.
    @Test("a Lua row fits its line at the width that brings it in")
    func luaLineFits() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = try Self.twoProfileModel()
        model.setAppWide { $0.modifierSides = true }
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let width = Self.size(of: .luaBindings, model, luaLine: true)
                .width
            #expect(width > 200, "\(code) drew nothing")
            #expect(
                width <= SettingsMetrics.wideRowMinWidth,
                "\(code): \(width)"
            )
        }
        #expect(
            Self.size(of: .luaBindings, model, luaLine: true).width
                > Self.size(of: .luaBindings, model).width,
            "the line changes nothing"
        )
    }

    @Test("every card fits with two profiles and every mark drawn")
    func cardsFit() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = try Self.twoProfileModel()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            for sides in [false, true] {
                model.setAppWide { $0.modifierSides = sides }
                for part in Self.parts {
                    let width = Self.size(of: part, model).width
                    #expect(width > 200, "\(code) \(part) drew nothing")
                    if part == .openApplications {
                        let tall = Self.size(of: part, model).height
                        let flat = Self.size(of: part, model, room: 2000)
                            .height
                        #expect(tall > flat, "\(code): never settled")
                    }
                    #expect(
                        width <= Self.column,
                        "\(code) \(part), sides \(sides): \(width)"
                    )
                }
            }
        }
    }

    /// The badge's slot is no width of a row without a clash.
    @Test("a mark takes room only while it draws, on demand")
    func marksOnDemand() {
        LocalizationManager.shared.select("en")
        func width(_ onDemand: Bool, _ reading: ConflictReading?) -> CGFloat {
            NSHostingController(
                rootView: KeyRecorderField(
                    name: "Tea",
                    combo: "ctrl+alt+t",
                    reading: reading,
                    narrowing: nil,
                    onRecord: { _ in },
                    sharedFrom: { nil },
                    onClear: { _ in }
                )
                .environment(\.recorderMarksOnDemand, onDemand)
                .environmentObject(RecorderCoordinator())
            )
            .sizeThatFits(in: CGSize(width: 600, height: 200)).width
        }
        let slot = KeyRecorderField.iconSlotWidth + 6
        #expect(width(false, nil) - width(true, nil) == slot)
        let twin = KeyBinding(combo: "ctrl+alt+t", lua: "b()", desc: "B")
        let tea = KeyBinding(combo: "ctrl+alt+t", lua: "a()", desc: "A")
        let clash = ConflictText.reading(
            for: tea,
            in: [tea, twin],
            config: GuiConfig(),
            system: .unread,
            sides: false
        )
        #expect(clash != nil, "the fixture has no clash")
        #expect(width(false, clash) == width(true, clash))
    }

    private static func size(
        of part: ShortcutsPagePart,
        _ model: SettingsModel,
        luaLine: Bool = false,
        room: CGFloat = column
    ) -> CGSize {
        let section = ShortcutsSection(model: model)
        let list = Binding(
            get: { model.config.layers[0].bindings },
            set: { model.config.layers[0].bindings = $0 }
        )
        let view = Group {
            if part == .appleShortcuts {
                AppleShortcutsCard(model: model, bindings: list)
            } else if part == .luaBindings {
                // As the card draws once it has read this width.
                AdvancedLuaGroup(
                    model: model,
                    bindings: list,
                    onAdd: {},
                    onScroll: { _ in },
                    showsLuaLine: luaLine
                )
            } else {
                section.actionGroup(
                    part,
                    expander: .ofDraft(model, layer: layer)
                )
            }
        }
        .environment(\.keybindingLayerName, layer)
        .environment(\.keybindingReservesTrashSlot, true)
        .environment(\.recorderMarksOnDemand, part != .pocket)
        .environment(
            \.shortcutReachWidth,
            model.shortcutReachWidth(layer: layer)
        )
        .recorderKeys(model)
        .environmentObject(RecorderCoordinator())
        .environmentObject(LocalizationManager.shared)
        let proposal = CGSize(width: room, height: 8000)
        guard part == .openApplications else {
            return NSHostingController(rootView: view)
                .sizeThatFits(in: proposal)
        }
        // The card reads its width before it settles on two lines;
        // unsettled, its names give way and any width fits.
        func own(_ width: CGFloat?) -> some View {
            // Its own height: the card fills any height offered.
            view.frame(width: width)
                .fixedSize(horizontal: false, vertical: true)
        }
        let host = NSHostingController(rootView: own(room))
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        for _ in 0..<5 {
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        host.rootView = own(nil)
        return host.sizeThatFits(in: proposal)
    }

    private static func twoProfileModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [KeyLayer(name: layer, bindings: bindings)]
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
