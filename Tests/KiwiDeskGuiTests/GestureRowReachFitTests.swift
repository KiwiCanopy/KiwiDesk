import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// With two profiles every Mouse & Trackpad row draws its "Applies
/// to" (#3225) as the small profile button (#4152 ▸ lane 5, the
/// gesture list), so both whole cards, setting rows included, fit
/// the narrowest page column under a legacy scroller in every
/// catalog, so neither card runs past the column's edge.
///
/// Main-actor spend: two cards hosted in a window per catalog,
/// each spun for 40 ms.
@Suite("Gesture cards fit with Applies to (#4152)", .serialized)
@MainActor
struct GestureRowReachFitTests {
    /// The card's outer width at the narrowest column.
    private static var column: CGFloat {
        SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
    }

    private static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    @Test("both cards fit the column with two profiles")
    func cardsFit() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = try Self.twoProfileModel()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        let catalog = SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        )
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            for device in [GestureInput.Device.mouse, .trackpad] {
                let (width, controls) = Self.card(model, device, catalog)
                // The seeded rows are drawn, not the setting row alone.
                #expect(controls > 10, "\(code) \(device): \(controls)")
                #expect(width > 200, "\(code) \(device) measured nothing")
                #expect(
                    width <= Self.column,
                    "\(code) \(device): \(width) in \(Self.column)"
                )
            }
        }
    }

    @Test("the button is filled while a row is not in every profile")
    func iconCarriesTheState() {
        let every = RuleReachControl.icon(everywhere: true)
        let some = RuleReachControl.icon(everywhere: false)
        #expect(every != some)
        #expect(some.hasSuffix(".fill") && !every.hasSuffix(".fill"))
        // The profile mark the sidebar draws (#4152 ▸ owner).
        #expect(every == SettingsDestination.profiles.symbol)
        #expect(some == every + ".fill")
    }

    /// The card as the page lays it out: in a window, so its rows
    /// seed on appear. Spun rather than awaited: the language picked
    /// is the process's, and a suite running in the gap would lay out
    /// in it.
    private static func card(
        _ model: SettingsModel,
        _ device: GestureInput.Device,
        _ catalog: SequenceActionCatalog
    ) -> (width: CGFloat, controls: Int) {
        let controls = SettingsCatalog.mouseTrackpad
        let card = GestureListCard(
            model: model,
            device: device,
            control: device == .mouse
                ? controls.naturalMouse : controls.naturalTrackpad,
            catalog: catalog
        )
        .environmentObject(RecorderCoordinator())
        .environmentObject(LocalizationManager.shared)
        let host = NSHostingController(rootView: card)
        let window = NSWindow(contentViewController: host)
        window.setContentSize(NSSize(width: column, height: 3000))
        defer { window.orderOut(nil) }
        for _ in 0..<4 {
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        var drawn = 0
        func count(_ view: NSView) {
            if String(describing: type(of: view)) == "_FocusRingView" {
                drawn += 1
            }
            view.subviews.forEach(count)
        }
        count(host.view)
        let size = host.sizeThatFits(in: CGSize(width: column, height: 4000))
        return (size.width, drawn)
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
