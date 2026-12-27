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
    /// What becomes of one row of the page.
    enum Fate: Equatable {
        case at(String, String, tick: String?)
        case here
        case everywhere
        case replaced
    }
    struct Added: Equatable {
        var chord: String
        var action: String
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
        let opened = rows(page)
        let others = profiles.keys.filter { $0 != page }.sorted()
        var onPage: [(row: Row, now: Shared, tick: String?)] = []
        for (row, fate) in fates {
            if case .at(let chord, let action, let tick) = fate {
                onPage.append(
                    (row, Shared(chord: chord, action: action), tick)
                )
            }
        }
        onPage.sort { $0.now.chord < $1.now.chord }
        let shows = Set(onPage.map(\.now.asRun))
            .union(added.map { $0.chord + " " + $0.action })
        for (row, fate) in fates where fate == .everywhere {
            switch row {
            case .shared(let tag): shared[tag] = nil
            case .own(let chord):
                for name in was.twins(page, chord) {
                    profiles[name]?.own[chord] = nil
                }
            }
        }
        // An added row: whose it is follows how the page has its action.
        var news: [Shared] = []
        for add in added {
            let row = Shared(chord: add.chord, action: add.action)
            let known = shared.filter { $0.value.action == add.action }
            let hidden = known.contains { tag, _ in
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
            if isLoaded && !hidden && (!known.isEmpty || !hadOwn) {
                news.append(row)
            }
        }
        // Every edit goes in, then a chord goes to the row put there.
        var put: Set<Int> = []
        for case (.shared(let tag), let now, let tick) in onPage {
            if shared[tag] != now || tick != nil { put.insert(tag) }
            shared[tag] = now
        }
        for row in news {
            next += 1
            shared[next] = row
            put.insert(next)
        }
        let ownChords = Set(
            onPage.compactMap { held -> String? in
                if case .own = held.row { return held.now.chord }
                return nil
            }
        ).union(added.map(\.chord)).subtracting(news.map(\.chord))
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
        for name in others {
            settle(name, from: was, page, onPage, shows)
            profiles[name]?.refused.formIntersection(shared.keys)
        }
        settlePage(page, onPage, added, news)
        dropCopies()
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
        _ onPage: [(row: Row, now: Shared, tick: String?)],
        _ shows: Set<String>
    ) {
        var mine = profiles[name] ?? Profile()
        // The rows of the action a tick replaces: none the page shows,
        // nor an addition beside a shared one.
        func replaced(_ action: String) -> [Row: Shared] {
            was.rows(name).filter { row, held in
                guard held.action == action, !shows.contains(held.asRun)
                else { return false }
                if case .shared = row {
                    return !onPage.contains { $0.row == row }
                }
                return !was.hasShared(name, action)
            }
        }
        // Every row that moves leaves before one is given.
        for case (.own(let chord), let now, let tick) in onPage
        where (tick ?? name) == name && was.twins(page, chord).contains(name)
            && was.profiles[page]?.own[chord].map({
                Shared(chord: chord, action: $0)
            }) != now
        {
            mine.own[chord] = nil
        }
        profiles[name] = mine
        let runs = runs(name)
        var gains: [String: String] = [:]
        for (row, now, tick) in onPage {
            switch row {
            case .shared(let tag):
                guard tick == name else { continue }
                mine.refused.remove(tag)
                for case (.own(let chord), _) in replaced(now.action) {
                    mine.own[chord] = nil
                }
                mine.own[now.chord] = nil
            case .own(let chord):
                let isTwin = was.twins(page, chord).contains(name)
                guard tick == name || (isTwin && tick == nil),
                    !runs.contains(now.asRun)
                else { continue }
                if !isTwin {
                    for held in replaced(now.action).keys {
                        switch held {
                        case .shared(let tag): mine.refused.insert(tag)
                        case .own(let chord): mine.own[chord] = nil
                        }
                    }
                }
                gains[now.chord] = now.action
            }
        }
        mine.own.merge(gains) { _, new in new }
        profiles[name] = mine
    }

    /// The page's profile runs exactly its page.
    private mutating func settlePage(
        _ page: String,
        _ onPage: [(row: Row, now: Shared, tick: String?)],
        _ added: [Added],
        _ news: [Shared]
    ) {
        var runs = onPage.map(\.now)
        runs += added.map { Shared(chord: $0.chord, action: $0.action) }
        var mine = Profile()
        for row in runs where !shared.values.contains(row) {
            mine.own[row.chord] = row.action
        }
        for (tag, row) in shared
        where !runs.contains(row) && mine.own[row.chord] == nil {
            mine.refused.insert(tag)
        }
        profiles[page] = mine
    }
}

extension KeyReachOracle.Shared {
    var asRun: String { "\(chord) \(action)" }
}
