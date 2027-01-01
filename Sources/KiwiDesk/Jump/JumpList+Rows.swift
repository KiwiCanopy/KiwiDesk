import Foundation
import KiwiDeskCore

/// The list's rows by kind, the ⌘ numbers they take and the headers
/// over them. The line of More windows (#4539) is a row the selection
/// reaches, so a row's place and its ⌘ number are two counts.
extension JumpList {
    enum Row: Equatable {
        case window(JumpSearch.Match)
        /// The line that opens and closes More windows.
        case more
        /// An Applications row (#3704).
        case app(JumpAppMatch)
    }

    /// The window rows drawn now, those of a closed More windows left
    /// out.
    var results: [JumpSearch.Match] {
        rows.compactMap {
            if case .window(let match) = $0 { match } else { nil }
        }
    }

    /// The Applications rows under a query on All, after the window
    /// rows; the selection and the ⌘ digits run on through them.
    var appResults: [JumpAppMatch] {
        rows.compactMap { if case .app(let app) = $0 { app } else { nil } }
    }

    var rowCount: Int { rows.count }

    /// The window at row `index`; nil on any other row.
    func windowRow(_ index: Int) -> JumpSearch.Match? {
        guard rows.indices.contains(index),
            case .window(let match) = rows[index]
        else { return nil }
        return match
    }

    /// The selected window row; nil on any other.
    var selected: JumpSearch.Match? { selection.flatMap(windowRow) }

    // MARK: - More windows

    /// Whether `entry` is drawn under More windows: never while
    /// something is typed, which ranks it with the rest.
    func isInMore(_ entry: JumpEntry) -> Bool {
        entry.isUnderMore && JumpSearch.isBlank(query)
    }

    /// Where the line of More windows is, nil without one.
    var moreIndex: Int? { rows.firstIndex(of: .more) }

    /// Whether its windows are drawn: as the user left it, else only
    /// where there is nothing else to list.
    var isMoreOpen: Bool {
        guard let line = moreIndex, moreCount > 0 else { return false }
        return windowRow(line + 1).map { isInMore($0.entry) } ?? false
    }

    /// Whether the selection is on the line of More windows.
    var isOnMore: Bool { selection != nil && selection == moreIndex }

    // MARK: - The ⌘ numbers

    /// The row the ⌘ digit at `place` picks, by result, never by
    /// scroll, an app row included; the line of More windows takes
    /// none.
    func row(ofDigit place: Int) -> Int? {
        guard place < Self.numbered else { return nil }
        let row = moreIndex.map { place < $0 ? place : place + 1 } ?? place
        return rows.indices.contains(row) ? row : nil
    }

    /// Which pick row `index` is, counted from 0; nil on the line of
    /// More windows.
    func place(ofRow index: Int) -> Int? {
        guard let line = moreIndex else { return index }
        return index == line ? nil : index < line ? index : index - 1
    }

    /// The ⌘ number of the pick at `place`, nil from the tenth on.
    /// The numbering runs on across the headers.
    static func number(ofRow place: Int?) -> Int? {
        place.flatMap { $0 < numbered ? $0 + 1 : nil }
    }

    // MARK: - The headers

    enum Section { case minimized, hidden, pocket, otherApps, applications }

    /// The first row of a window `matches` holds for, those under
    /// More windows left out: its line is their header.
    private func first(_ matches: (JumpEntry) -> Bool) -> Int? {
        rows.indices.first { index in
            windowRow(index).map {
                !isInMore($0.entry) && matches($0.entry)
            } ?? false
        }
    }

    /// Where the Other apps section starts, nil without one: the
    /// first row of an app the lens on does not hold, which ranks
    /// after every member's (#2103 ruling 36). Its rows take no
    /// further header.
    var otherAppsStart: Int? { first(\.isOtherApp) }

    /// Where the Hidden section starts, nil without one.
    var hiddenStart: Int? { first { !$0.isOtherApp && $0.isHiddenApp } }

    /// Where the Minimized section starts, nil without one: the
    /// first minimized window, which ranks after every open one.
    var minimizedStart: Int? {
        first {
            !$0.isOtherApp && !$0.isHiddenApp && $0.status == .minimized
        }
    }

    /// Where the Pocket section starts, nil without one (#2446).
    var pocketStart: Int? { first { !$0.isOtherApp && $0.isPocketed } }

    /// The section header drawn above row `index`, if one starts
    /// there.
    func section(at index: Int) -> Section? {
        if index == minimizedStart { return .minimized }
        if index == hiddenStart { return .hidden }
        if index == pocketStart { return .pocket }
        if index == otherAppsStart { return .otherApps }
        if index == appsStart { return .applications }
        return nil
    }

    /// How many section headers the list draws.
    var sectionCount: Int {
        [
            minimizedStart, hiddenStart, pocketStart, otherAppsStart,
            appsStart,
        ].compactMap { $0 }.count
    }
}
