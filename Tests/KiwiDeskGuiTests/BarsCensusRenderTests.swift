import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The Bars area renders FROM the census (#678 Phase 2): the
/// census owns placement, `BarsRowOrder` owns display order.
/// These pin the two together — every `.bars`-area census key
/// appears in exactly the order list its placement names, so a
/// census row added, retiered or moved without a renderer
/// update is a red test, not a silently missing control.
@Suite("Bars render ↔ census parity")
struct BarsCensusRenderTests {
    private func censusRows(
        _ container: SettingsContainer,
        _ tier: SettingTier
    ) -> Set<SettingKey> {
        Set(
            SettingKey.allCases.filter {
                $0.placement.area == .bars
                    && $0.placement.container == container
                    && $0.placement.tier == tier
            }
        )
    }

    @Test("KiwiShelf at-rest rows are the census's")
    func kiwishelfAtRest() {
        let rendered =
            BarsRowOrder.kiwishelfShow + BarsRowOrder.kiwishelfAtRest
        #expect(Set(rendered) == censusRows(.kiwishelf, .atRest))
        #expect(rendered.count == Set(rendered).count)
    }

    @Test("KiwiShelf drawer rows are the census's show-more set")
    func kiwishelfDrawers() {
        let rendered =
            BarsRowOrder.kiwishelfDurations
            + BarsRowOrder.kiwishelfStyle
            + BarsRowOrder.kiwishelfMargins
        #expect(Set(rendered) == censusRows(.kiwishelf, .showMore))
        #expect(rendered.count == Set(rendered).count)
    }

    @Test("the Pocket's and Each bar's cards draw every row open")
    func openCards() {
        for (order, container) in [
            (BarsRowOrder.pocket, SettingsContainer.pocket),
            (BarsRowOrder.eachBar, .eachBar),
        ] {
            #expect(Set(order) == censusRows(container, .atRest))
            #expect(censusRows(container, .showMore).isEmpty)
            #expect(order.count == Set(order).count)
        }
    }

    /// A bar card draws its choices open and its numbers in one
    /// drawer at its foot (#2507); the App Bar card, whose one
    /// number would make a one-row drawer, keeps every row open.
    @Test(
        "A bar card draws the census's open rows and its drawer",
        arguments: [
            (
                SettingsContainer.spaceBar,
                BarsRowOrder.spaceBar,
                BarsRowOrder.spaceBarTuning
            ),
            // No drawer list: whatever the census tiers behind
            // one is a row the card never mounts.
            (.appBar, BarsRowOrder.appBar, [SettingKey]()),
        ]
    )
    func barCardRows(
        container: SettingsContainer,
        open: [SettingKey],
        drawer: [SettingKey]
    ) {
        #expect(Set(open) == censusRows(container, .atRest))
        #expect(Set(drawer) == censusRows(container, .showMore))
        let all = open + drawer
        #expect(all.count == Set(all).count)
        #expect(drawer.isEmpty || drawer.count > 1)
    }

    /// The area's render knows exactly five containers; a
    /// sixth would mount nowhere, so it must fail loud here
    /// rather than ship an unreachable row.
    @Test("the Bars area holds the shelf, Pocket and bar cards")
    func onlyTheDrawnContainers() {
        let containers = Set(
            SettingKey.allCases
                .filter { $0.placement.area == .bars }
                .compactMap { $0.placement.container }
        )
        #expect(
            containers == [
                .kiwishelf, .pocket, .eachBar, .spaceBar, .appBar,
            ]
        )
    }

    /// A hidden bar's shortcut still shows it, so no bar
    /// container greys for a bar's value (#761): every container's
    /// gate is gone, and the resolver answers nil for each even
    /// with every bar hidden.
    @Test("no bar container greys for a bar's value")
    func noContainerGreys() {
        var settings = TilingSettings()
        settings.spaceBarStyle.visibility = .hidden
        settings.monocle.appBar.visibility = .hidden
        settings.scrolling.appBar.visibility = .hidden
        for container in [
            SettingsContainer.kiwishelf, .pocket, .eachBar, .spaceBar,
            .appBar,
        ] {
            #expect(container.gate == nil)
        }
        let exempt = Set(
            SettingKey.allCases.filter {
                $0.placement.area == .bars
                    && $0.placement.exemptFromContainerGate
            }
        )
        #expect(exempt.isEmpty)
    }

    /// Core's `appBarHost(for:)` is "the one place that decides
    /// which layouts host an App Bar"; Each bar draws one
    /// visibility row per such layout. Pin the two together,
    /// derived from Core: a third hosting layout added in Core reds
    /// here until Each bar learns it — otherwise no row could
    /// set that layout's App Bar (#527's failure).
    @Test("Each bar's App Bar rows are Core's hosting set")
    func appBarRowsMatchCoreHosting() {
        let rows = Set(
            BarsRowOrder.eachBar
                .filter {
                    if case .layoutAppBar = $0 { return true }
                    return false
                }
                .map(\.id)
        )
        let hosts = Set(
            LayoutMode.allCases
                .filter {
                    TilingSettings().appBarHost(for: $0) != nil
                }
                .map { "settings.\($0.rawValue).appBar.visibility" }
        )
        #expect(rows == hosts)
    }
}
