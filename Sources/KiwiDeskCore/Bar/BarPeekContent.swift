import AppKit

/// What a hovered bar item asks a peek of (#1946): the windows it
/// stands for and how they read. Core turns it into content when
/// the peek shows, never before.
enum BarPeekSource: Equatable {
    /// A Space Bar app glyph: one app's windows.
    case glyph([WindowID])
    /// A Space Bar `+n` disc: windows of several apps.
    case overflow([WindowID])
    /// An App Bar item that hides text (#1514): its members.
    case appItem([WindowID])
    /// A collapsed Space chip (#1945): every window its Space holds.
    case space([WindowID])
    /// An overflow mark (#2235): the windows one end of a run
    /// hides, nearest the edge first.
    case run([WindowID])
    /// The pocket plate (#2678): the windows inside, in put-in
    /// order, then the apps' own pocket windows (#2923).
    case pocket([WindowID])
    /// The Space Bar's lineup cell (#4230): the lineup's name, nil
    /// where none shows. No window event renames one, and a change
    /// redraws the cell, so the name cannot go stale here.
    case lineup(String?)

    var windows: [WindowID] {
        switch self {
        case .glyph(let ids), .overflow(let ids), .appItem(let ids),
            .space(let ids), .run(let ids), .pocket(let ids):
            ids
        case .lineup: []
        }
    }

    /// Whether its list sets apps' own pocket windows apart under
    /// the Pocket Keys header, each with its key (#2923): the
    /// pocket's alone, the peek and its menu alike.
    var keysPocketWindows: Bool {
        if case .pocket = self { return true }
        return false
    }

    /// Whether this is a LIST — an overflow disc or a collapsed
    /// Space, which stand for windows the chip did not draw however
    /// few, or more than one window — the one predicate a glyph's
    /// click, VoiceOver's press and the hold read (#1946). A
    /// one-window glyph or App Bar item is a label: its click
    /// picks, its peek never holds. A collapsed chip is clicked as
    /// a chip, so its list reads at the hold and the check alone
    /// (#1945).
    var isList: Bool {
        switch self {
        case .overflow, .space, .run, .pocket: true
        case .glyph, .appItem: windows.count > 1
        case .lineup: false
        }
    }

    /// How a list held open by a click grows (#2563, #2571).
    enum Growth: Equatable {
        /// Out of the overflow mark's pill, which becomes its header.
        case fromPill
        /// Out of a bar item, across the gap to where the list rests.
        case outOfItem
    }

    /// How a click-held list grows, nil for a peek the hover opens
    /// (#2571 ▸ Ruling): every list but a collapsed Space's chip,
    /// whose click is its switch (#1945). A click-held list opens on
    /// no hover, holds until a close — never on the pointer leaving —
    /// and takes the keyboard. Its readers ask this or
    /// `opensOnClick`, never the source's case.
    var clickGrowth: Growth? {
        switch self {
        case .run: .fromPill
        case .overflow, .pocket: .outOfItem
        case .glyph, .appItem: isList ? .outOfItem : nil
        case .space, .lineup: nil
        }
    }

    /// Whether a click alone opens and holds this source's list.
    var opensOnClick: Bool { clickGrowth != nil }

    /// What the peek's group header carries (#2649): a list its
    /// app's icon and name; a one-window label drops what its item
    /// already shows — an App Bar label both, a Space Bar glyph's
    /// the icon, its name the one app identity a glyph lacks.
    var header: BarPeekContent.Header {
        guard !isList else { return .full }
        switch self {
        case .appItem: return .none
        case .glyph: return .name
        case .overflow, .space, .run, .pocket, .lineup: return .full
        }
    }

}

/// What a peek shows (#1946, the owner's ruling): one group per
/// app, its header above its windows — what a header draws is the
/// source's `header` (#2649) — every window a row — an
/// untitled one named as the glyph menu names it (#1947) — and
/// each row its window's button.
struct BarPeekContent: Equatable {
    /// One window's row: the window it picks, its name, and
    /// whether it holds the system focus — its check (#2063).
    struct Row: Equatable {
        let window: WindowID
        let title: String
        var focused = false
        /// The app's Pocket key, drawn after the title, on a row
        /// of the Pocket Keys section (#2923).
        var chord: String?
        /// That key in words, for a list that speaks (#2974).
        var spokenChord: String?
    }

    /// What a group's header draws (#2649).
    enum Header: Equatable {
        /// The app's icon and name: every list's groups (#2571).
        case full
        /// The name alone: a Space Bar glyph's label.
        case name
        /// No header: an App Bar label, the title row alone.
        case none
    }

    struct Group: Equatable {
        let app: String
        /// The app's icon; the content's `header` says whether it
        /// draws (#2571, #2649).
        let icon: NSImage?
        /// One per window shown, in row order.
        let rows: [Row]
        /// Every window the group stands for, shown or not.
        let windowCount: Int
        /// Whether it lists apps' own pocket windows, under the
        /// Pocket Keys header (#2923).
        var keyed = false

        var titles: [String] { rows.map(\.title) }

    }

    let groups: [Group]
    /// What every group's header draws, the source's (#2649).
    let header: Header
    /// A list's peek reserves the trailing check column on every
    /// row, checked or not, so no title moves with focus (#2063).
    let checks: Bool
    /// What an empty Pocket's click holds in place of rows (#2941).
    private(set) var empty: Empty?
    /// Whether the peek itself speaks: the empty Pocket's, which no
    /// menu twins. The lineup cell speaks for its own (#4230).
    private(set) var speaks = false

    /// The windows shown, top to bottom: the rows' order.
    var order: [WindowID] { groups.flatMap { $0.rows.map(\.window) } }

    /// Every window the peek stands for.
    var windowCount: Int { groups.reduce(0) { $0 + $1.windowCount } }

    private init(groups: [Group], header: Header, checks: Bool) {
        self.groups = groups
        self.header = header
        self.checks = checks
    }

    /// Text and no window row: an empty Pocket's (#2941), or the
    /// lineup's name, which `speaks` leaves to its cell (#4230).
    init(empty: Empty, speaks: Bool = true) {
        self.init(groups: [], header: .full, checks: false)
        self.empty = empty
        self.speaks = speaks
    }

    /// Whether the peek has anything to show.
    var hasNothingToShow: Bool { groups.isEmpty && empty == nil }

    /// `count` windows in order — the first, or the last
    /// `fromEnd` — each group keeping the count it stands for; a
    /// group left with none is dropped.
    func keeping(_ count: Int, fromEnd: Bool = false) -> BarPeekContent {
        var left = count
        var kept: [Group] = []
        for group in fromEnd ? groups.reversed() : groups where left > 0 {
            let rows =
                fromEnd
                ? Array(group.rows.suffix(left))
                : Array(group.rows.prefix(left))
            left -= rows.count
            kept.append(
                Group(
                    app: group.app,
                    icon: group.icon,
                    rows: rows,
                    windowCount: group.windowCount,
                    keyed: group.keyed
                )
            )
        }
        return BarPeekContent(
            groups: fromEnd ? kept.reversed() : kept,
            header: header,
            checks: checks
        )
    }

    /// Groups `rows` per app NAME in first-seen order, every row
    /// kept — a lone window titled as its app included (owner,
    /// #1946) — on the key the bars group by, so a glyph standing
    /// for sibling processes of one app (#1785) is one group.
    /// `header` sets what each group's header draws: a list's wears
    /// its app's icon, a one-app list's too (#2571); a label's drops
    /// what its item shows (#2649). A list (`checks`) checks the row
    /// of `focus` (#2063). `keyed` rows group the same way after
    /// every other group, each wearing its `chord` (#2923).
    @MainActor
    init(
        rows: [BarWindowRow],
        checks: Bool = false,
        focus: WindowID? = nil,
        header: Header = .full,
        keyed: [BarWindowRow] = [],
        chord: (WindowID) -> String? = { _ in nil },
        spokenChord: (WindowID) -> String? = { _ in nil }
    ) {
        self.checks = checks
        self.header = header
        func grouped(_ rows: [BarWindowRow], keyed: Bool) -> [Group] {
            var order: [BarWindowRow] = []
            var byApp: [String: [Row]] = [:]
            for row in rows {
                if byApp[row.app] == nil { order.append(row) }
                byApp[row.app, default: []].append(
                    Row(
                        window: row.window,
                        title: SpaceBarWindowMenu.windowName(row.title),
                        focused: checks && row.window == focus,
                        chord: keyed ? chord(row.window) : nil,
                        spokenChord: keyed ? spokenChord(row.window) : nil
                    )
                )
            }
            return order.map { first in
                let all = byApp[first.app] ?? []
                return Group(
                    app: first.app,
                    icon: first.icon,
                    rows: all,
                    windowCount: all.count,
                    keyed: keyed
                )
            }
        }
        groups = grouped(rows, keyed: false) + grouped(keyed, keyed: true)
    }
}
