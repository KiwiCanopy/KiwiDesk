import Testing

@testable import KiwiDesk

/// The sidebar's order and clusters (#4152 ▸ Ruling 2).
@Suite("Settings sidebar order")
struct SettingsSidebarOrderTests {
    @Test("rows run in the ruled order, every page once")
    func ruledOrder() {
        #expect(
            SettingsSidebarOrder.rows == [
                .spaces, .layoutDefaults, .screens, .bars,
                .gapsAndBorders, .looks,
                .shortcuts, .mouseTrackpad, .kiwiHub, .appRules,
                .kiwiVision,
                .profiles, .ai, .general, .macChecklist,
            ]
        )
        #expect(
            Set(SettingsSidebarOrder.rows)
                == Set(SettingsDestination.allCases)
        )
    }

    @Test("This Profile is one cluster; Whole App is three")
    func clusters() {
        let groups = SettingsSidebarOrder.groups
        #expect(groups.map(\.title) == [.thisProfile, .wholeApp])
        #expect(groups[0].clusters.count == 1)
        #expect(groups[1].clusters.map(\.count) == [3, 2, 4])
    }

    /// The groups hold the scopes search groups by, and every row
    /// offered is one the one predicate reaches (#18).
    @Test("groups share the scopes' membership and the predicate")
    func membership() {
        let groups = SettingsSidebarOrder.groups
        let members = groups.map { Set($0.clusters.flatMap { $0 }) }
        #expect(members[0] == Set(SettingsDestination.thisProfile))
        #expect(members[1] == Set(SettingsDestination.wholeApp))
        for editing in [true, false] {
            let offered = SettingsSidebarOrder.offered(
                editingStoredProfile: editing
            )
            let rows = offered.flatMap { $0.clusters.flatMap { $0 } }
            let reached = SettingsDestination.allCases.filter {
                $0.isReachable(editingStoredProfile: editing)
            }
            #expect(Set(rows) == Set(reached))
        }
    }

    @Test("a stored profile's edit drops the profileless rows")
    func storedEditOffers() {
        let offered = SettingsSidebarOrder.offered(
            editingStoredProfile: true
        )
        let rows = offered.flatMap { $0.clusters.flatMap { $0 } }
        #expect(!rows.contains(.general))
        #expect(!rows.contains(.kiwiVision))
        #expect(!rows.contains(.kiwiHub))
        #expect(rows.contains(.appRules))
        // AI, General and the checklist go; their cluster with
        // Profiles stays for Profiles alone.
        #expect(offered[1].clusters.map(\.count) == [2, 1, 1])
        let live = SettingsSidebarOrder.offered(
            editingStoredProfile: false
        )
        #expect(live == SettingsSidebarOrder.groups)
    }

    @Test("a hidden page lands on the first reachable row")
    func landing() {
        #expect(
            SettingsSidebarOrder.landing(
                .general,
                editingStoredProfile: true
            ) == .spaces
        )
        #expect(
            SettingsSidebarOrder.landing(
                .general,
                editingStoredProfile: false
            ) == .general
        )
        #expect(
            SettingsSidebarOrder.firstReachable(
                editingStoredProfile: true
            ) == SettingsSidebarOrder.rows.first
        )
    }
}
