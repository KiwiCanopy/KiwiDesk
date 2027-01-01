import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The KiwiHub page against the census: the Sides card (#4166), one
/// setting with a row per side, the Spaces side card (#4460), a
/// row per part, the Space overview's (#4528) and the Clipboard
/// history card (#4167), a row per setting.
@Suite("KiwiHub render ↔ census parity")
struct KiwiHubCensusRenderTests {
    @Test("the card lists exactly its census rows")
    func listsMatchCensus() {
        let placed = SettingKey.allCases.filter {
            $0.placement.area == .kiwiHub
        }
        #expect(!placed.isEmpty)
        #expect(
            Set(placed.compactMap { $0.placement.container })
                == Set(KiwiHubRowOrder.byContainer.keys)
        )
        for (container, order) in KiwiHubRowOrder.byContainer {
            let rows = placed.filter {
                $0.placement.container == container
            }
            #expect(Set(order) == Set(rows))
            #expect(order.count == rows.count)
        }
        #expect(KiwiHubRowOrder.bespokeContainers == [.kiwiHubSides])
    }

    @Test("the setting's label is the card's title")
    @MainActor func rowAnchorsOnTheCard() {
        for key in KiwiHubRowOrder.sides {
            guard case .key(let label) = key.text.label else {
                Issue.record("\(key.id) has no static label")
                continue
            }
            #expect(SettingsCatalog.kiwiHub.sides.key == label)
        }
    }

    @Test("each overview row draws its own label, and greys by its gate")
    @MainActor func overviewRows() {
        let controls = SettingsCatalog.kiwiHub
        let drawn: [SettingKey: SettingsControl] = [
            .desktopOverview(.spaceIcons): controls.spaceIcons,
            .desktopOverview(.layoutSymbols): controls.layoutSymbols,
        ]
        #expect(Set(drawn.keys) == Set(KiwiHubRowOrder.overview))
        let gates = { DesktopOverviewGates(guiManaged: $0, isSideOn: $1) }
        for (key, control) in drawn {
            #expect(key.text.label == control.key.map(SettingLabel.key))
            #expect(gates(true, true).inertReason(for: key) == nil)
            #expect(gates(true, false).inertReason(for: key) == .sideOff)
            #expect(gates(false, true).inertReason(for: key) == .luaOwned)
            #expect(gates(false, false).inertReason(for: key) == .luaOwned)
            #expect(
                Set(key.placement.gate?.runtimeConditions ?? [])
                    == [.luaOwnsConfig, .desktopsSideOff]
            )
        }
    }

    @Test("each Space overview row draws its own label, greyed by Lua")
    @MainActor func spaceOverviewRows() {
        let controls = SettingsCatalog.kiwiHub
        let drawn: [SettingKey: SettingsControl] = [
            .spaceOverview(.screens): controls.spaceOverviewScreens,
            .spaceOverview(.showNames): controls.spaceOverviewNames,
            .spaceOverview(.windowPreviews): controls.spaceOverviewPreviews,
        ]
        #expect(Set(drawn.keys) == Set(KiwiHubRowOrder.spaceOverview))
        for (key, control) in drawn {
            #expect(key.text.label == control.key.map(SettingLabel.key))
            // macOS decides it, so init.lua greys it no more than Settings.
            guard key != .spaceOverview(.windowPreviews) else {
                #expect(!SpaceOverviewGates.resolved.contains(key))
                #expect(key.placement.gate == nil)
                continue
            }
            #expect(!SpaceOverviewGates(guiManaged: true).isInert(key))
            #expect(SpaceOverviewGates(guiManaged: false).isInert(key))
            #expect(
                key.placement.gate?.runtimeConditions == [.luaOwnsConfig]
            )
        }
    }

    @Test("each clipboard row draws its own label, and greys by its gate")
    @MainActor func clipboardRows() {
        let controls = SettingsCatalog.kiwiHub
        let drawn: [SettingKey: SettingsControl] = [
            .clipboard(.removeAfter): controls.removeAfter,
            .clipboard(.historyLimit): controls.historyLimit,
            .clipboard(.skipLargerThan): controls.skipLarger,
            .clipboard(.recordRemoteCopies): controls.otherDevices,
            .clipboard(.clear): controls.clearHistory,
        ]
        #expect(Set(drawn.keys) == Set(KiwiHubRowOrder.clipboard))
        let off = ClipboardHistoryGates(
            isOn: false,
            problem: nil,
            knowsSettings: true
        )
        let on = ClipboardHistoryGates(
            isOn: true,
            problem: nil,
            knowsSettings: true
        )
        let damaged = ClipboardHistoryGates(
            isOn: true,
            problem: .unreadable,
            knowsSettings: true
        )
        for (key, control) in drawn {
            #expect(key.text.label == control.key.map(SettingLabel.key))
            #expect(off.inertReason(for: key) == .off)
            #expect(on.inertReason(for: key) == nil)
            let named = key.placement.gate?.runtimeConditions ?? []
            #expect(named.contains(.clipboardOff))
            #expect(
                (damaged.inertReason(for: key) == .settingsUnreadable)
                    == named.contains(.clipboardSettingsUnreadable)
            )
        }
    }
}
