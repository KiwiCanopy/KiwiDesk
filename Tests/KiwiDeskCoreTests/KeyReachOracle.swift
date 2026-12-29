/// What an edited page of shortcuts leaves each profile with, stated on
/// its own (#4312): a shared row is a tag, a profile refuses tags and
/// has own rows by chord. It takes edits as tags and never sees a page,
/// so the code's matching of rows is really tested.
struct KeyReachOracle: Equatable {
    struct Shared: Equatable {
        var chord: String
        var action: String
    }
    struct Profile: Equatable {
        var refused: Set<Int> = []
        var own: [String: String] = [:]
    }
    enum Row: Hashable {
        case shared(Int)
        case own(String)
    }
    /// Whose a row on the page is: as it stands, or as picked.
    enum Reach: Equatable {
        case standard
        /// Everyone's; these other profiles take it back too.
        case shared(Set<String>)
        /// The page's and these others'.
        case listed(Set<String>)
    }
    /// What becomes of one row of the page.
    enum Fate: Equatable {
        case at(String, String, Reach)
        case here
        case everywhere
        case replaced
    }
    struct Added: Equatable {
        var chord: String
        var action: String
        var reach = Reach.standard
    }
    /// A row the page shows after its edits.
    private struct Item {
        /// The row it was; nil for an added one.
        var row: Row?
        var was: Shared?
        var now: Shared
        var isShared: Bool
        /// The other profiles it is written in.
        var others: Set<String>
        /// The shared row it is written as.
        var tag: Int?

        var isEdit: Bool { was != now }
    }

    var shared: [Int: Shared]
    var profiles: [String: Profile]
    private var next = 1000

    init(shared: [Int: Shared], profiles: [String: Profile]) {
        self.shared = shared
        self.profiles = profiles
    }

    func rows(_ name: String) -> [Row: Shared] {
        let profile = profiles[name] ?? Profile()
        var rows: [Row: Shared] = [:]
        for (chord, action) in profile.own {
            rows[.own(chord)] = Shared(chord: chord, action: action)
        }
        for (tag, row) in shared
        where !profile.refused.contains(tag) && profile.own[row.chord] == nil {
            rows[.shared(tag)] = row
        }
        return rows
    }

    func runs(_ name: String?) -> Set<String> {
        let rows = name.map { Array(self.rows($0).values) }
        return Set(
            (rows ?? Array(shared.values)).map { "\($0.chord) \($0.action)" }
        )
    }

    /// What `name`'s file holds: its own rows, and what it leaves out.
    func file(_ name: String) -> [String] {
        let mine = profiles[name] ?? Profile()
        return mine.own.map { "\($0.key) \($0.value)" }.sorted()
            + mine.refused.compactMap { shared[$0].map { "-\($0.asRun)" } }
            .sorted()
    }

    /// Whether `name` has a shared row of `action`, so an own one of it
    /// is its addition.
    private func hasShared(_ name: String, _ action: String) -> Bool {
        rows(name).contains { row, held in
            if case .shared = row { return held.action == action }
            return false
        }
    }

    mutating func save(
        _ page: String,
        isLoaded: Bool,
        _ fates: [Row: Fate],
        _ added: [Added]
    ) {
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
                for name in was.twins(page, chord) {
                    profiles[name]?.own[chord] = nil
                }
            }
        }
        var items = items(page, from: was, isLoaded, fates, added)
        writeShared(&items, fates, was.rows(page))
        for name in profiles.keys where name != page {
            settle(name, from: was, page, items)
        }
        settlePage(page, fates, items)
        for name in profiles.keys {
            profiles[name]?.refused.formIntersection(shared.keys)
        }
        dropCopies()
    }

    private func items(
        _ page: String,
        from was: Self,
        _ isLoaded: Bool,
        _ fates: [Row: Fate],
        _ added: [Added]
    ) -> [Item] {
        let opened = was.rows(page)
        var items: [Item] = []
        for (row, fate) in fates {
            guard case .at(let chord, let action, let reach) = fate
            else { continue }
            var item = Item(
                row: row,
                was: opened[row],
                now: Shared(chord: chord, action: action),
                isShared: false,
                others: []
            )
            switch (reach, row) {
            case (.shared(let names), _):
                item.isShared = true
                item.others = names
            case (.listed(let names), _): item.others = names
            case (.standard, .shared): item.isShared = true
            case (.standard, .own(let chord)):
                item.others = Set(was.twins(page, chord))
            }
            items.append(item)
        }
        // An added row: whose it is follows how the page has its action.
        for add in added {
            var item = Item(
                now: Shared(chord: add.chord, action: add.action),
                isShared: false,
                others: []
            )
            switch add.reach {
            case .shared(let names):
                item.isShared = true
                item.others = names
            case .listed(let names): item.others = names
            case .standard:
                let known = shared.filter { $0.value.action == add.action }
                let isHidden = known.contains { tag, _ in
                    switch fates[.shared(tag)] {
                    case .at?, .replaced?: false
                    case .here?, .everywhere?, nil: true
                    }
                }
                let hadOwn = opened.contains { held, value in
                    guard case .own = held else { return false }
                    return value.action == add.action
                        && fates[held] != .everywhere
                }
                item.isShared =
                    isLoaded && !isHidden && (!known.isEmpty || !hadOwn)
            }
            items.append(item)
        }
        return items
    }

    /// Every edit goes in, then a chord goes to the row put there.
    private mutating func writeShared(
        _ items: inout [Item],
        _ fates: [Row: Fate],
        _ opened: [Row: Shared]
    ) {
        var put: Set<Int> = []
        for at in items.indices where items[at].isShared {
            var picked = true
            if case .shared(let tag)? = items[at].row {
                items[at].tag = tag
                if fates[.shared(tag)]
                    == .at(
                        items[at].now.chord,
                        items[at].now.action,
                        .standard
                    )
                {
                    picked = false
                }
            } else {
                next += 1
                items[at].tag = next
            }
            guard let tag = items[at].tag else { continue }
            if picked || items[at].isEdit { put.insert(tag) }
            shared[tag] = items[at].now
        }
        let ownChords = items.filter { !$0.isShared }.map(\.now.chord)
        for (row, fate) in fates where fate == .replaced {
            guard case .shared(let tag) = row, let held = opened[row],
                !ownChords.contains(held.chord)
            else { continue }
            shared[tag] = nil
        }
        let taken = Set(put.compactMap { shared[$0]?.chord })
        shared = shared.filter {
            put.contains($0.key) || !taken.contains($0.value.chord)
        }
    }

    /// An own row equal to a shared one its profile follows is no value
    /// of its own (#4299).
    private mutating func dropCopies() {
        for name in profiles.keys {
            for (tag, row) in shared
            where profiles[name]?.own[row.chord] == row.action
                && profiles[name]?.refused.contains(tag) == false
            {
                profiles[name]?.own[row.chord] = nil
            }
        }
    }

    /// The profiles that were given the own row on `chord` with `page`.
    private func twins(_ page: String, _ chord: String) -> [String] {
        guard let action = profiles[page]?.own[chord],
            !hasShared(page, action)
        else { return [] }
        return profiles.keys.filter {
            $0 != page && profiles[$0]?.own[chord] == action
                && !hasShared($0, action)
        }
    }

    private mutating func settle(
        _ name: String,
        from was: Self,
        _ page: String,
        _ items: [Item]
    ) {
        let mineToo = items.filter { $0.others.contains(name) }
        func isTwin(_ item: Item) -> Bool {
            guard case .own(let chord)? = item.row else { return false }
            return was.twins(page, chord).contains(name)
        }
        // Every row that moves leaves before one is given.
        for item in mineToo where !item.isShared && item.isEdit {
            switch item.row {
            case .own(let chord)? where isTwin(item):
                profiles[name]?.own[chord] = nil
            case .shared(let tag)?: profiles[name]?.refused.insert(tag)
            default: break
            }
        }
        let runs = runs(name)
        var mine = profiles[name] ?? Profile()
        var gains: [String: String] = [:]
        // The rows of the action a tick replaces: none the page shows,
        // nor an addition beside a shared one.
        func replace(_ action: String, sharedToo: Bool) {
            for (row, held) in was.rows(name) where held.action == action {
                if items.contains(where: { $0.now == held }) { continue }
                switch row {
                case .shared(let tag):
                    if sharedToo, !items.contains(where: { $0.row == row }) {
                        mine.refused.insert(tag)
                    }
                case .own(let chord):
                    if !was.hasShared(name, action) { mine.own[chord] = nil }
                }
            }
        }
        for item in mineToo {
            if item.isShared {
                item.tag.map { _ = mine.refused.remove($0) }
                replace(item.now.action, sharedToo: false)
                mine.own[item.now.chord] = nil
                continue
            }
            let has = runs.contains(item.now.asRun)
            guard item.isEdit || !has else { continue }
            if case .shared(let tag)? = item.row { mine.refused.insert(tag) }
            guard !has else { continue }
            if !isTwin(item) { replace(item.now.action, sharedToo: true) }
            gains[item.now.chord] = item.now.action
        }
        mine.own.merge(gains) { _, new in new }
        profiles[name] = mine
    }

    /// The page's profile runs exactly its page. What it left out stays
    /// left out, whatever sits on its chord, until the row is back; a
    /// shared row covered by one of its own is only covered.
    private mutating func settlePage(
        _ page: String,
        _ fates: [Row: Fate],
        _ items: [Item]
    ) {
        var mine = Profile(refused: profiles[page]?.refused ?? [])
        for item in items where !item.isShared {
            mine.own[item.now.chord] = item.now.action
            if case .shared(let tag)? = item.row, item.isEdit {
                mine.refused.insert(tag)
            }
        }
        for (tag, row) in shared {
            let isShown = items.contains { $0.now == row }
            if fates[.shared(tag)] == .here
                || !isShown && mine.own[row.chord] == nil
            {
                mine.refused.insert(tag)
            }
        }
        profiles[page] = mine
    }
}

extension KeyReachOracle.Shared {
    var asRun: String { "\(chord) \(action)" }
}
