import KiwiDeskCore

/// The sidebar's groups and the clusters inside them (#4152 ▸
/// Ruling 2). A page not built yet has no row; a later lane
/// inserts its row into its cluster, and the gaps stay put.
enum SettingsSidebarOrder {
    /// One titled group: its clusters, drawn with a gap between.
    struct Group: Equatable {
        let title: SettingsSidebarGroupTitle
        let clusters: [[SettingsDestination]]
    }

    static let groups: [Group] = [
        Group(
            title: .thisProfile,
            clusters: [
                [
                    .spaces, .layoutDefaults, .screens, .bars,
                    .gapsAndBorders, .looks,
                ]
            ]
        ),
        Group(
            title: .wholeApp,
            clusters: [
                [.shortcuts, .mouseTrackpad, .kiwiHub],
                [.appRules, .kiwiVision],
                [.profiles, .ai, .general, .macChecklist],
            ]
        ),
    ]

    /// Every row in drawing order.
    static var rows: [SettingsDestination] {
        groups.flatMap { $0.clusters.flatMap { $0 } }
    }

    /// The groups as drawn: the #18 stored-profile axis drops a
    /// row, and a cluster it empties leaves with its gap.
    static func offered(
        editingStoredProfile: Bool
    ) -> [Group] {
        groups.compactMap { group in
            let clusters = group.clusters
                .map {
                    $0.filter {
                        $0.isReachable(
                            editingStoredProfile: editingStoredProfile
                        )
                    }
                }
                .filter { !$0.isEmpty }
            return clusters.isEmpty
                ? nil : Group(title: group.title, clusters: clusters)
        }
    }

    /// Where a page the edit target hides falls back to: the first
    /// row drawn, asked of the order so a reorder carries over.
    static func firstReachable(
        editingStoredProfile: Bool
    ) -> SettingsDestination {
        rows.first {
            $0.isReachable(editingStoredProfile: editingStoredProfile)
        } ?? .spaces
    }

    /// `destination` itself while drawn, else the first row.
    static func landing(
        _ destination: SettingsDestination,
        editingStoredProfile: Bool
    ) -> SettingsDestination {
        destination.isReachable(
            editingStoredProfile: editingStoredProfile
        )
            ? destination
            : firstReachable(editingStoredProfile: editingStoredProfile)
    }
}

/// A sidebar group's title, the old Home groups' keys.
enum SettingsSidebarGroupTitle: Hashable {
    case thisProfile
    case wholeApp

    @MainActor var text: String {
        switch self {
        case .thisProfile:
            return L("home.group.this_profile", "This Profile")
        case .wholeApp: return L("home.group.whole_app", "Whole App")
        }
    }
}
