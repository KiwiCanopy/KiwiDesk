import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A gesture row's "Applies to" (#3225) stands on a line of its own
/// under the action at the narrowest page column (#4152 ▸ 2b,
/// ui-designer): every face it can wear for 12-character profile
/// names, its ⚠ included, fits that line under a legacy scroller in
/// every catalog, and a two-profile card still fits the column. A
/// longer profile name may truncate; its whole text rides the hover
/// and the spoken value.
///
/// Main-actor spend: one hosted label per face and two hosted
/// gesture lists per catalog.
@Suite("Gesture rows place Applies to (#4152)", .serialized)
@MainActor
struct GestureRowReachFitTests {
    private static var interior: CGFloat {
        SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }

    /// The reach line, at the row's text indent.
    private static var reachLine: CGFloat {
        interior - GestureListRow.textIndent
    }

    private static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    private static let names = [
        "Workstation1", "Laptop-Home1", "Studio-Desk1",
    ]

    @Test("every face of Applies to fits its line in every catalog")
    func facesFit() {
        defer { LocalizationManager.shared.select("en") }
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            let faces = [
                RuleReachWords.allProfiles,
                L("app_rules.reach.only", "%1$@ only", Self.names[0]),
                RuleReachWords.group(Array(Self.names.prefix(2))),
                RuleReachWords.group(Self.names),
            ]
            for face in faces {
                let width = Self.faceWidth(face)
                #expect(width > 20, "\(code) “\(face)” measured nothing")
                #expect(
                    width <= Self.reachLine,
                    "\(code) “\(face)”: \(width) in \(Self.reachLine)"
                )
            }
        }
    }

    @Test("a card with Applies to fits the column in every catalog")
    func cardFits() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = try Self.twoProfileModel()
        #expect(model.offersReachColumn, "the fixture offers no reach")
        let catalog = SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        )
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            for device in [GestureInput.Device.mouse, .trackpad] {
                let width = Self.listWidth(model, device, catalog)
                #expect(width > 200, "\(code) \(device) measured nothing")
                #expect(
                    width <= Self.interior,
                    "\(code) \(device): \(width) in \(Self.interior)"
                )
            }
        }
    }

    /// The control's label as it draws it, the ⚠ beside it.
    private static func faceWidth(_ face: String) -> CGFloat {
        let label = HStack(spacing: 4) {
            AppRuleMenuLabel(text: face)
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
        }
        return NSHostingView(rootView: label.fixedSize())
            .fittingSize.width
    }

    /// Two stored profiles, so every bound row offers its reach.
    private static func twoProfileModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile(names[0]))
        try core.profiles.write(profile(names[1]))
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

    private static func listWidth(
        _ model: SettingsModel,
        _ device: GestureInput.Device,
        _ catalog: SequenceActionCatalog
    ) -> CGFloat {
        let entries = GestureListEdits.rows(
            in: model.gestureLayerMap,
            on: device,
            scope: model.gestureScope
        ).map { GestureListEntry($0) }
        let offered = GestureListEdits.inputs(on: device)
        let list = VStack(alignment: .leading, spacing: 10) {
            ForEach(entries) { entry in
                GestureListRow(
                    model: model,
                    entry: .constant(entry),
                    others: [],
                    offered: offered,
                    catalog: catalog,
                    open: .constant(Set(entries.map(\.id))),
                    onUnbound: {},
                    onRemove: {}
                )
            }
        }
        let hosted = list.environmentObject(RecorderCoordinator())
        return NSHostingController(rootView: hosted)
            .sizeThatFits(in: CGSize(width: interior, height: 4000))
            .width
    }
}
