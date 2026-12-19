import KiwiDeskCore

/// One entry of a profile row's Make Default control (#4088): a
/// screen count known on this Mac, as that profile stands to it.
struct DefaultCountChoice: Equatable, Identifiable {
    let count: Int
    /// Whether the profile has a setup for the count, one it
    /// remembers included.
    let isInProfile: Bool
    /// Whether the profile is this Mac's default for the count.
    let isDefault: Bool
    var id: Int { count }

    /// Every profile's counts, the counts it is the default for and
    /// the connected one, ascending: each row offers the same counts
    /// (owner, 2026-12-20), no default's count left out.
    static func all(
        for summary: ProfileSummary,
        among summaries: [ProfileSummary],
        connected: Int
    ) -> [DefaultCountChoice] {
        summaries
            .reduce(into: Set([connected])) {
                $0.formUnion($1.counts)
                $0.formUnion($1.defaultCounts)
            }
            // 0 stands for "no screens known".
            .filter { $0 > 0 }
            .sorted()
            .map {
                DefaultCountChoice(
                    count: $0,
                    isInProfile: summary.knows(count: $0),
                    isDefault: summary.defaultCounts.contains($0)
                )
            }
    }

    /// Whether some count is left to become a default, which is
    /// while the control shows.
    static func offersOne(_ choices: [DefaultCountChoice]) -> Bool {
        choices.contains { !$0.isDefault }
    }
}
