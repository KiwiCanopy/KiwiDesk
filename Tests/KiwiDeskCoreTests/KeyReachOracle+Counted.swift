/// What an edit of the page reaches in the other profiles without a tick:
/// the rows a trash's "everywhere" counts, and the shared row a new one of
/// its action replaces.
extension KeyReachOracle {
    mutating func removeEverywhere(_ page: String, _ fates: [Row: Fate]) {
        let was = self
        for (row, fate) in fates where fate == .everywhere {
            switch row {
            case .shared(let tag):
                shared[tag] = nil
                // A shared row's label counts an own row that runs the
                // same too (#4393).
                guard let gone = was.shared[tag] else { continue }
                for name in profiles.keys
                where name != page
                    && was.profiles[name]?.own[gone.chord] == gone.action
                {
                    profiles[name]?.own[gone.chord] = nil
                }
            case .own(let chord):
                // So does an own row's label, once another profile owns
                // it too: a shared row that runs the same (#4440).
                guard !was.twins(page, chord).isEmpty,
                    let action = was.profiles[page]?.own[chord]
                else { continue }
                let others = profiles.keys.filter {
                    $0 != page && was.profiles[$0]?.own[chord] == action
                }
                for name in others {
                    profiles[name]?.own[chord] = nil
                }
                let gone = Shared(chord: chord, action: action)
                shared = shared.filter { $0.value != gone }
            }
        }
    }

    /// A row that turns shared takes the place of the shared ones of its
    /// action the page does not show, in each profile that gets it
    /// (#4395, #4457); the rest keep the old one.
    mutating func settleReplaced(_ page: String, _ items: [Item]) {
        let shown = Set(items.compactMap(\.tag))
        for item in items where item.isShared {
            if case .shared? = item.row { continue }
            guard let new = item.tag, shared[new] != nil else { continue }
            for (tag, row) in shared
            where !shown.contains(tag) && row.action == item.now.action {
                let others = profiles.keys.filter {
                    $0 != page && rows($0)[.shared(tag)] != nil
                }
                let getting = others.filter { rows($0)[.shared(new)] != nil }
                for name in getting { profiles[name]?.refused.insert(tag) }
                if getting.count == others.count { shared[tag] = nil }
            }
        }
    }
}
