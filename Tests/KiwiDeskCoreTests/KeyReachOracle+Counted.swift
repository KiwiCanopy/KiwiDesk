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
    /// action the page gave up, in each profile that gets it (#4395,
    /// #4457); the rest keep the old one. Beside one the page still
    /// shows, only those it had until now are given up.
    mutating func settleReplaced(
        _ page: String,
        from was: Self,
        _ items: [Item]
    ) {
        // The shared row an item has been all along, an added one that
        // spells out a row the page left out included.
        func known(_ item: Item) -> Int? {
            if case .shared(let tag)? = item.row { return tag }
            guard item.row == nil else { return nil }
            return was.shared.first { $0.value == item.now }?.key
        }
        let opened = was.rows(page)
        let shown = Set(items.compactMap(\.tag) + items.compactMap(known))
        for item in items where item.isShared && known(item) == nil {
            guard let new = item.tag, shared[new] == item.now
            else { continue }
            let isFurther = items.contains {
                known($0) != nil && $0.now.action == item.now.action
            }
            for (tag, row) in shared
            where !shown.contains(tag) && row.action == item.now.action
                && (!isFurther || opened[.shared(tag)] != nil)
            {
                let others = profiles.keys.filter {
                    $0 != page && rows($0)[.shared(tag)] != nil
                }
                let getting = others.filter {
                    rows($0).values.contains(item.now)
                }
                for name in getting { profiles[name]?.refused.insert(tag) }
                if getting.count == others.count { shared[tag] = nil }
            }
        }
    }
}
