import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// With two profiles every Mouse & Trackpad row draws its "Applies
/// to" (#3225) as the small profile button (#4152 ▸ lane 5, the
/// gesture list), so both whole cards, setting rows included, fit
/// the narrowest page column under a legacy scroller in every
/// catalog, and end at one edge.
///
/// Main-actor spend: two cards hosted in a window per catalog.
@Suite("Gesture cards fit with Applies to (#4152)", .serialized)
@MainActor
struct GestureRowReachFitTests {
    /// The card's outer width at the narrowest column.
    private static var column: CGFloat {
        SettingsShellWidth.goalColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
    }

    private static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    @Test("both cards fit the column with two profiles")
    func cardsFit() async throws {
        defer { LocalizationManager.shared.select("en") }
        let model = try Self.twoProfileModel()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        let catalog = SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        )
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            var widths: [CGFloat] = []
            for device in [GestureInput.Device.mouse, .trackpad] {
                let width = await Self.cardWidth(model, device, catalog)
                #expect(width > 200, "\(code) \(device) measured nothing")
                #expect(
                    width <= Self.column,
                    "\(code) \(device): \(width) in \(Self.column)"
                )
                widths.append(width)
            }
            #expect(
                Set(widths).count == 1,
                "\(code): the cards end at \(widths)"
            )
        }
    }

    @Test("the button is filled while a row is not in every profile")
    func iconCarriesTheState() {
        let every = RuleReachControl.icon(everywhere: true)
        let some = RuleReachControl.icon(everywhere: false)
        #expect(every != some)
        #expect(some.hasSuffix(".fill") && !every.hasSuffix(".fill"))
    }

    /// The card as the page lays it out: in a window, so its rows
    /// seed on appear.
    private static func cardWidth(
        _ model: SettingsModel,
        _ device: GestureInput.Device,
        _ catalog: SequenceActionCatalog
    ) async -> CGFloat {
        let children = SettingsCatalog.shortcuts.gestures.children
        let card = GestureListCard(
            model: model,
            device: device,
            control: device == .mouse
                ? children.naturalMouse : children.naturalTrackpad,
            catalog: catalog
        )
        .environmentObject(RecorderCoordinator())
        .environmentObject(LocalizationManager.shared)
        let host = NSHostingController(rootView: card)
        let window = NSWindow(contentViewController: host)
        window.setContentSize(NSSize(width: column, height: 3000))
        defer { window.orderOut(nil) }
        var turns = 0
        _ = await pollUntil(every: .milliseconds(50)) {
            turns += 1
            return turns > 4
        }
        return host.sizeThatFits(
            in: CGSize(width: column, height: 4000)
        ).width
    }

    /// Two stored profiles, so every bound row offers its reach.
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
