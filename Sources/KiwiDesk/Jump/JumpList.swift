import Foundation
import KiwiDeskCore

/// The panel's list state over one opening's snapshot (#1875):
/// the query, the ranked results and the selection. Pure, so the
/// keys' rulings — preselection, the wrap, the result numbering —
/// are held without a panel.
struct JumpList {
    let snapshot: JumpSnapshot
    private(set) var query = ""
    /// Every row the keys reach, in the order drawn.
    private(set) var rows: [Row] = []
    /// Index into `rows`; nil while there are none, and where
    /// `withholdExtra` took it from an extra window.
    private(set) var selection: Int?
    /// Whether the user opened or closed More windows (#4539); nil
    /// until they do, which leaves it to `isMoreOpen`'s default.
    private(set) var moreToggled: Bool?
    /// How many windows More windows holds now.
    private(set) var moreCount = 0
    /// The app strip's tile (#3135): 0 is All, `n` the snapshot's
    /// app `n − 1`, whose rows alone the list then shows.
    private(set) var tile = 0
    /// The apps holding a match for `query`; every app while it is
    /// empty. A tile outside it dims and takes no pick.
    private(set) var matchedApps: Set<pid_t> = []
    /// Whether the strip shows (#3168): from a step off All until
    /// the panel closes or the side changes (#3769), All included,
    /// so ⌃⌥J opens on the list alone and the panel never jumps
    /// once it showed. A query
    /// alone never shows it (#3704).
    private(set) var stripShown = false
    /// The apps the Applications section ranks (#3704): installed
    /// or running, with no row here.
    let candidates: [JumpAppCandidate]

    /// Results that take a ⌘ number.
    static let numbered = 9

    init(snapshot: JumpSnapshot, candidates: [JumpAppCandidate] = []) {
        self.snapshot = snapshot
        self.candidates = candidates
        build()
        selection = preselected
    }

    /// Lays out `rows` for the query, the tile and the fold.
    private mutating func build() {
        let all = JumpSearch.matches(snapshot.entries, query: query)
        matchedApps =
            query.isEmpty
            ? Set(snapshot.apps.map(\.pid)) : Set(all.map(\.entry.pid))
        let shown =
            stripApp.map { app in
                all.filter { $0.entry.pid == app.pid }
            } ?? all
        moreCount = shown.filter { isInMore($0.entry) }.count
        let open = moreToggled ?? (moreCount == shown.count)
        rows = []
        var line = false
        for match in shown {
            let folds = isInMore(match.entry)
            if folds, !line {
                rows.append(.more)
                line = true
            }
            if !folds || open { rows.append(.window(match)) }
        }
        if tile == 0 {
            rows += Self.appMatches(candidates, query: query).map(Row.app)
        }
    }

    /// Row 1, which the line of More windows never is.
    private var preselected: Int? {
        rows.firstIndex { $0 != .more } ?? (rows.isEmpty ? nil : 0)
    }

    /// Re-ranks for `text` over every app, typing returning the
    /// strip to All (#3135); row 1 is preselected either way.
    mutating func setQuery(_ text: String) {
        guard text != query else { return }
        query = text
        tile = 0
        build()
        selection = preselected
    }

    /// Opens More windows on its first row, or closes it with the
    /// selection on its line (#4539), dropping the rows of `gone`,
    /// which may not change what the press was meant to do.
    mutating func toggleMore(dropping gone: Set<JumpEntry.Target> = []) {
        let opens = !isMoreOpen
        drop(gone)
        guard moreIndex != nil else { return }
        moreToggled = opens
        build()
        selection = moreIndex.map { opens ? $0 + 1 : $0 }
    }

    /// The list over a later reading (#3951): the query, the strip
    /// and the selection stay, each moving to a neighbour only where
    /// what it was on is gone.
    mutating func refresh(
        _ fresh: JumpSnapshot,
        candidates: [JumpAppCandidate]
    ) {
        let before = self
        self = JumpList(
            snapshot: before.snapshot.refreshed(by: fresh),
            candidates: candidates
        )
        settle(from: before)
    }

    /// Without the rows of `gone`; the rest as `refresh` keeps it.
    mutating func drop(_ gone: Set<JumpEntry.Target>) {
        guard !gone.isEmpty else { return }
        let before = self
        self = JumpList(
            snapshot: snapshot.dropping(gone),
            candidates: candidates
        )
        settle(from: before)
    }

    private mutating func settle(from before: JumpList) {
        // Open stays open where a window joins the list beside it; a
        // tile's own default is not the whole list's.
        moreToggled =
            before.moreToggled
            ?? (before.tile == 0 && before.isMoreOpen ? true : nil)
        query = before.query
        build()
        let tiles = snapshot.apps.map(\.pid)
        if before.tile > 0,
            let app = Self.settled(
                before.tile - 1,
                from: before.snapshot.apps.map(\.pid),
                to: tiles
            ), tileMatches(app + 1)
        {
            pickTile(app + 1)
        }
        stripShown = before.stripShown
        guard before.selection != nil else {
            selection = preselected
            withholdExtra()
            return
        }
        selection = Self.settled(
            before.selection,
            from: before.rowIDs,
            to: rowIDs
        )
    }

    /// Moves the selection by `delta` rows, clamped at both ends;
    /// with `wrap`, one row past an end lands on the other (#2897).
    mutating func step(_ delta: Int, wrap: Bool = false) {
        guard rowCount > 0 else { return }
        guard let selection else {
            self.selection = preselected
            return
        }
        self.selection = Self.stepped(
            selection,
            by: delta,
            count: rowCount,
            wrap: wrap
        )
    }

    /// `index` moved by `delta` within `count`, clamped; with `wrap`
    /// a single step past an end lands on the other, a page never.
    static func stepped(
        _ index: Int,
        by delta: Int,
        count: Int,
        wrap: Bool
    ) -> Int {
        let next = index + delta
        if wrap, abs(delta) == 1, !(0..<count).contains(next) {
            return delta < 0 ? count - 1 : 0
        }
        return min(max(next, 0), count - 1)
    }

    /// Selects no extra window unasked while the last-app shortcut is
    /// held: a let-go can come before the list is drawn (#4539).
    mutating func withholdExtra() {
        guard let entry = selected?.entry else { return }
        if entry.isExtra || isInMore(entry) { selection = nil }
    }

    /// Selects row `index` where one exists.
    mutating func select(_ index: Int) {
        guard index >= 0, index < rowCount else { return }
        selection = index
    }

    /// Puts the strip on tile `index` where it holds a match; the
    /// list narrows to that app's matches, row 1 selected.
    mutating func pickTile(_ index: Int) {
        guard index != tile, tileMatches(index) else { return }
        tile = index
        build()
        selection = preselected
        if index != 0 { stripShown = true }
    }
}
