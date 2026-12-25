import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The KiwiHub page against the census (#4166): one card, one
/// setting, a row per side.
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
        #expect(
            KiwiHubRowOrder.bespokeContainers
                == Set(KiwiHubRowOrder.byContainer.keys)
        )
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
}
