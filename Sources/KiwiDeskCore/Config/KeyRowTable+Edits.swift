import Foundation

/// How far each row of an edited page reaches.
public struct KeyPageReach: Equatable, Sendable {
    /// One page row's standing.
    public struct Row: Equatable, Sendable {
        /// The reach it has while nothing is picked.
        public var standard: RuleReach
        /// The one it is written at.
        public var written: RuleReach
        /// Whether a rename alone made `standard` narrower (#4441).
        public var isNarrowed = false
        /// Whether a further own row of an action the page has
        /// elsewhere, shared or picked: no other profile's to tick
        /// (#4302).
        public var isFurther = false
        /// Whether another profile has the row with this one, so a × or
        /// a trash asks how far it goes.
        public var isOthersToo: Bool {
            if case .listed(let holders) = standard {
                return holders.count > 1
            }
            return true
        }
        /// The row each other profile loses to this one, which takes
        /// its chord there (#4382).
        public var evicted: [String: KeyRow] = [:]
    }

    /// By the page row's id.
    public internal(set) var rows: [UUID: Row] = [:]
}

/// An edited page written into the table (#4312). Every edit is told by
/// the row it was made on; all of them go in first, and who keeps a
/// contested chord is settled once, afterwards.
struct KeyPageEdit {
    let page: KeyPageDraft
    let link: KeyPageLink
    /// The table the edits are made on, and as they leave it.
    let before: KeyRowTable
    var table: KeyRowTable
    /// The profiles that have each layer; `sharedLayers` are the
    /// base's.
    let holders: [String: Set<String>]
    let sharedLayers: Set<String>
    var reach = KeyPageReach()
    /// The shared row each shared page row is written as, by its place
    /// on the page.
    private(set) var written: [Int: UUID] = [:]
    /// The shared rows an edit put where they are.
    private(set) var moved: Set<UUID> = []

    init(
        _ page: KeyPageDraft,
        link: KeyPageLink,
        table: KeyRowTable,
        holders: [String: Set<String>],
        sharedLayers: Set<String>
    ) {
        self.page = page
        self.link = link
        before = table
        self.table = table
        self.holders = holders
        self.sharedLayers = sharedLayers
    }

    var editing: String { page.profile }

    mutating func run() {
        // Which rows stay needs the reach of the ones on the page, and
        // an added one's reach needs what a recorded removal left.
        for gone in link.gone where removal(of: gone) != nil {
            remove(gone)
        }
        decideReaches()
        for gone in link.gone where removal(of: gone) == nil {
            settleUnrecorded(gone)
        }
        for at in link.rows.indices where isShared(at) { writeShared(at) }
        reachOthers()
        // In this order: each reads who runs a row once the one before
        // has moved it.
        settleRenamed()
        settleCleared()
        settleSharedChords()
        settleCovered()
        settleReplaced()
        settleMarks()
        // A file marks a chord, so a row without one cannot be left out.
        let live = Set(
            table.shared.filter { !$0.binding.combo.isEmpty }.map(\.id)
        )
        for profile in table.profiles {
            table.marks[profile]?.formIntersection(live)
        }
        noteEvicted()
    }

    /// What the page's own profile leaves out: what it did, less a row
    /// that is back on the page, and each one it was told to. A mark
    /// outlives an own row put on its chord. `encodeKeys` adds the
    /// shared rows the page just does not have.
    private mutating func settleMarks() {
        var marks = table.marks[editing] ?? []
        for at in link.rows.indices {
            guard let id = link.rows[at].sharedID else { continue }
            let isLeft =
                !isShared(at)
                && before.row(.shared(id))?.runsAs(link.rows[at].row) == false
            if isLeft { marks.insert(id) } else { marks.remove(id) }
        }
        for gone in link.gone where removal(of: gone) != nil {
            if let id = gone.sharedID { marks.insert(id) }
        }
        table.marks[editing] = marks
    }

    func isShared(_ at: Int) -> Bool {
        reach.rows[link.rows[at].row.id]?.written.isShared == true
    }

    // MARK: - Rows that left

    func removal(of gone: KeyPageLink.Gone) -> RuleRemoval? {
        gone.openedID.flatMap { page.removals[$0] } ?? renamedAway(gone)
    }

    private mutating func remove(_ gone: KeyPageLink.Gone) {
        guard let id = gone.sharedID else {
            removeCounted(gone)
            return
        }
        if removal(of: gone) == .everywhere {
            table.shared.removeAll { $0.id == id }
        }
        for other in table.profiles
        where other != editing && removes(gone, from: other)
            && before.rows(for: other).contains(where: {
                $0.runsAs(gone.row)
            })
        {
            // One it repeats in its own words goes too.
            table.own[other]?.removeAll { $0.runsAs(gone.row) }
            table.marks[other, default: []].insert(id)
        }
    }

    private mutating func settleUnrecorded(_ gone: KeyPageLink.Gone) {
        guard let id = gone.sharedID, isDropped(gone) else { return }
        table.shared.removeAll { $0.id == id }
    }

    /// A shared row that left with no word on how far goes everywhere,
    /// unless a row that is not everyone's took its chord here, or the
    /// page has no such layer, whose rows are the layer pass's (#2022).
    private func isDropped(_ gone: KeyPageLink.Gone) -> Bool {
        guard gone.sharedID != nil,
            page.layers.contains(where: { $0.name == gone.row.layer })
        else { return false }
        let covered = link.rows.indices.contains { at in
            !isShared(at) && link.rows[at].row.sharesChord(with: gone.row)
        }
        return !covered && !isReleased(gone)
    }

    /// Whether a row that left the page leaves `profile` with it.
    func removes(_ gone: KeyPageLink.Gone, from profile: String) -> Bool {
        switch removal(of: gone) {
        case .everywhere?, .shared?: true
        case .here?: false
        case .from(let names)?: names.contains(profile)
        case nil: isDropped(gone)
        }
    }

    // MARK: - Reaches

    private mutating func decideReaches() {
        for at in link.rows.indices {
            let linked = link.rows[at]
            let usual = standardReach(linked)
            let standard = renamed(usual, linked)
            reach.rows[linked.row.id] = KeyPageReach.Row(
                standard: standard,
                written: scoped(
                    page.picks[linked.row.id] ?? standard,
                    linked
                ),
                isNarrowed: standard != usual
            )
        }
        settleReleased()
        for at in link.rows.indices {
            let row = link.rows[at].row
            guard page.picks[row.id] == nil, !isShared(at) else { continue }
            let isFurther = link.rows.indices.contains {
                let other = link.rows[$0].row
                return $0 != at && other.sharesAction(with: row)
                    && (isShared($0) || page.picks[other.id] != nil)
            }
            reach.rows[row.id]?.isFurther = isFurther
        }
    }

    /// In a layer the base does not have, "shared" is the layer's
    /// holders': one row never puts the layer back in every profile
    /// (#2022).
    private func scoped(_ reach: RuleReach, _ linked: KeyPageLink.Row)
        -> RuleReach
    {
        let layer = linked.row.layer
        guard reach.isShared, !sharedLayers.contains(layer) else {
            return reach
        }
        return .listed((holders[layer] ?? []).union([editing]))
    }

    private func standardReach(_ linked: KeyPageLink.Row) -> RuleReach {
        if linked.sharedID != nil { return .shared(joining: []) }
        let alone = RuleReach.listed([editing])
        if case .own? = linked.ref, let ref = linked.ref,
            let row = before.row(ref)
        {
            let twins = before.twins(of: row, in: editing)
            return .listed(Set(twins.keys).union([editing]))
        }
        if let holders = holdersOfReplaced(linked) { return .listed(holders) }
        guard page.isLoaded else { return alone }
        // A new row of an action follows how this page has it: its own
        // where the page leaves a shared one out, else as the others.
        let shown = Set(link.rows.compactMap(\.sharedID))
        let shared = table.shared.filter {
            $0.sharesAction(with: linked.asked)
        }
        if shared.contains(where: { row in
            !shown.contains(row.id) && !isUnrecorded(row.id)
        }) {
            return alone
        }
        if !shared.isEmpty { return .shared(joining: []) }
        let hadOwn = before.held(by: editing).contains { held in
            held.isOwn && held.row.sharesAction(with: linked.asked)
                && !link.gone.contains {
                    $0.row.id == held.row.id && removal(of: $0) == .everywhere
                }
        }
        return hadOwn ? alone : scoped(.shared(joining: []), linked)
    }

    /// Whether the shared row `id` left the page with no word on it.
    private func isUnrecorded(_ id: UUID) -> Bool {
        link.gone.contains { $0.sharedID == id && removal(of: $0) == nil }
    }

    // MARK: - Shared rows

    private mutating func writeShared(_ at: Int) {
        let linked = link.rows[at]
        if let id = linked.sharedID,
            let place = table.shared.firstIndex(where: { $0.id == id })
        {
            let old = table.shared[place]
            let isEdit = !old.isWritten(as: linked.row)
            // A layer pass renames ahead of this, but for no page.
            table.shared[place].layer = linked.row.layer
            if isEdit || linked.copyOf == nil {
                table.shared[place].binding = worded(linked, over: old.binding)
            }
            if isEdit || page.picks[linked.row.id] != nil {
                moved.insert(id)
            }
            written[at] = id
            return
        }
        var row = linked.row
        if case .own(_, let id)? = linked.ref { row.binding.id = id }
        if table.shared.contains(where: { $0.id == row.id }) {
            row.binding.id = UUID()
        }
        // Behind the row it follows on the page.
        let ahead = written.filter {
            $0.key < at && link.rows[$0.key].row.layer == row.layer
        }.max { $0.key < $1.key }?.value
        let place =
            ahead.flatMap { id in
                table.shared.firstIndex { $0.id == id }.map { $0 + 1 }
            }
            ?? table.shared.lastIndex { $0.layer == row.layer }
            .map { $0 + 1 } ?? table.shared.count
        table.shared.insert(row, at: place)
        moved.insert(row.id)
        written[at] = row.id
    }

    /// The page's row over the shared `old`: the shared words stay
    /// except where the page changed them, since a page shows its
    /// profile's own. Words alone, on a page that is not loaded, are
    /// that profile's.
    func worded(_ linked: KeyPageLink.Row, over old: KeyBinding)
        -> KeyBinding
    {
        let now = linked.row.binding
        let isEdit = !old.sameAction(as: now)
        guard isEdit || page.isLoaded else { return old }
        guard !now.isSequence, !old.isSequence else {
            guard isEdit else { return old }
            var tree = now
            tree.id = old.id
            return tree
        }
        let seen = linked.opened ?? old
        var row = now
        row.id = old.id
        let words = linked.copyOf == nil ? now.meta : seen.meta
        row.meta = words.restoring(old.meta, whereUnchangedFrom: seen.meta)
        if now.lua == old.lua, now.label == seen.label, now.kind == seen.kind {
            row.label = old.label
            row.kind = old.kind
        }
        return row
    }

    /// One shared row per chord: a row an edit put there wins over one
    /// no edit named, which goes everywhere.
    private mutating func settleSharedChords() {
        let moved = moved
        let won = Set(
            table.shared.filter { moved.contains($0.id) }
                .compactMap(KeyRowPlace.init)
        )
        guard !won.isEmpty else { return }
        table.shared.removeAll { row in
            !moved.contains(row.id)
                && KeyRowPlace(row).map(won.contains) == true
        }
    }
}
