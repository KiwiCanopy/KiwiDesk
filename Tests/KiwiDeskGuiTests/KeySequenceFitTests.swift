import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Key sequences card, a tree open down to a Lua key's editor at
/// the deepest level that steps in, fits the narrowest column in
/// every catalog (#4152 ▸ lane 5c).
///
/// Main-actor spend: the card mounted twice per catalog, settled by a
/// short run-loop spin.
@Suite("Key sequences fit the narrowest column (#4152)", .serialized)
@MainActor
struct KeySequenceFitTests {
    private static let layer = KeyLayer.defaultName
    /// A clash with the row beside it, so the leader's ⚠ draws.
    private static let chord = "lctrl+lalt+lcmd+lshift+h"

    private static func column(_ page: CGFloat) -> CGFloat {
        page - LegacyScrollerGutter.width - SettingsMetrics.paneInset * 2
    }

    private static func tree() -> KeyBinding {
        var lua = KeyBinding(
            combo: "lctrl+lalt+lcmd+lshift+t",
            lua: "KiwiDesk.reload_config()",
            kind: .custom,
            desc: "Reload the config and go back to the left"
        )
        lua.group = "Kitchen"
        var node = lua
        for level in 0..<SequenceNodeRow.indentCap {
            node = KeyBinding.sequence(
                combo: level == 3 ? chord : "lctrl+lalt+lcmd+lshift+w",
                label: "Windows of the living room",
                steps: [node, SequenceTree.newEndKey(combo: "b")]
            )
        }
        return node
    }

    @Test("an open tree fits with two profiles and every mark drawn")
    func treeFits() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = try Self.model()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        let root = try #require(
            model.config.layers[0].bindings.first { $0.isSequence }
        )
        var deepest = root
        while let next = deepest.steps?.first { deepest = next }
        model.openSequence(root.id)
        let folded = Self.size(model, SettingsShellWidth.narrowestColumn)
        model.openLuaWell(deepest.id)
        #expect(model.nav.openRow?.id == root.id)
        let column = Self.column(SettingsShellWidth.narrowestColumn)
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            for sides in [false, true] {
                model.setAppWide { $0.modifierSides = sides }
                let size = Self.size(model, SettingsShellWidth.narrowestColumn)
                #expect(
                    size.height > folded.height + LuaWell.bodyHeight,
                    "\(code) drew no editor"
                )
                #expect(
                    size.width <= column,
                    "\(code), sides \(sides): \(size.width)"
                )
            }
        }
    }

    /// `size` reports a card too wide for its column, or `treeFits`
    /// proves nothing.
    @Test("a column too narrow for the tree shows in its measure")
    func measureSeesAnOverflow() throws {
        LocalizationManager.shared.select("en")
        let model = try Self.model()
        let root = try #require(
            model.config.layers[0].bindings.first { $0.isSequence }
        )
        model.openSequence(root.id)
        let page =
            120 + LegacyScrollerGutter.width + SettingsMetrics.paneInset * 2
        #expect(Self.column(page) == 120)
        #expect(Self.size(model, page).width > 122)
    }

    /// "Actions: 4" comes in at this width, beside the drawn marks.
    @Test("a sequence's row fits its word at the width that brings it in")
    func wordFits() throws {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = try Self.model()
        model.setAppWide { $0.modifierSides = true }
        let card =
            SettingsMetrics.wideRowMinWidth
            + SettingsMetrics.sectionPlateInset * 2
        let page =
            card + LegacyScrollerGutter.width
            + SettingsMetrics.paneInset * 2
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let width = Self.size(model, page).width
            #expect(width <= card, "\(code): \(width)")
        }
    }

    /// The card's own least width once it has read `page`'s column.
    private static func size(
        _ model: SettingsModel,
        _ page: CGFloat
    ) -> CGSize {
        let list = Binding(
            get: { model.config.layers[0].bindings },
            set: { model.config.layers[0].bindings = $0 }
        )
        let view = KeySequencesCard(
            model: model,
            bindings: list,
            expander: .ofDraft(model, layer: layer),
            onScroll: { _ in }
        )
        .environment(\.keybindingLayerName, layer)
        .environment(\.keybindingReservesTrashSlot, true)
        .environment(\.recorderMarksOnDemand, true)
        .environment(
            \.shortcutReachWidth,
            model.shortcutReachWidth(layer: layer)
        )
        .recorderKeys(model)
        .environmentObject(RecorderCoordinator())
        .environmentObject(LocalizationManager.shared)
        func own(_ width: CGFloat?) -> some View {
            // Its own height: the card fills any height offered.
            view.frame(width: width)
                .fixedSize(horizontal: false, vertical: true)
        }
        let host = NSHostingController(rootView: own(column(page)))
        // The window asks for no content size: working it out at every
        // layout is dear for a tree this deep (#4478).
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.setContentSize(NSSize(width: column(page), height: 2000))
        window.isReleasedWhenClosed = false
        defer { window.close() }
        for _ in 0..<5 {
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        host.rootView = own(nil)
        return host.sizeThatFits(
            in: CGSize(width: column(page), height: 8000)
        )
    }

    private static func model() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        var twin = tree()
        twin.label = "Other"
        config.layers = [KeyLayer(name: layer, bindings: [tree(), twin])]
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
