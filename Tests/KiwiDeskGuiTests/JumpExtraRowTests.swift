import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A row only a query lists (#4525) in KiwiHub's window list: absent
/// at rest and from the strip and its counts, and after the open
/// windows under a query, ahead of the Minimized header.
@MainActor
@Suite("KiwiHub rows that need a query (#4525)")
struct JumpExtraRowTests {
    private func row(
        _ id: UInt32,
        pid: pid_t,
        _ title: String,
        status: JumpEntry.Status = .shown,
        extra: Bool = false,
        needsQuery: Bool? = nil
    ) -> JumpEntry {
        JumpEntry(
            target: .window(WindowID(id)),
            pid: pid,
            app: "App \(pid)",
            title: title,
            space: "1",
            spaceIcon: nil,
            status: status,
            isExtra: extra,
            needsQuery: needsQuery ?? extra
        )
    }

    private func snapshot(
        _ entries: [JumpEntry],
        yours: JumpEntry? = nil
    ) -> JumpSnapshot {
        JumpSnapshot(entries: entries, here: "1", hereIcon: nil, yours: yours)
    }

    private func ids(_ list: JumpList) -> [JumpEntry.Target] {
        list.results.map(\.entry.target)
    }

    @Test("a query lists it after the open windows, under no header")
    func placedAfterOpen() {
        var list = JumpList(
            snapshot: snapshot([
                row(1, pid: 10, "a video", extra: true),
                row(2, pid: 10, "a video", status: .minimized),
                row(3, pid: 10, "a video"),
            ])
        )
        #expect(ids(list) == [.window(WindowID(3)), .window(WindowID(2))])
        list.setQuery("video")
        #expect(
            ids(list) == [3, 1, 2].map { .window(WindowID($0)) }
        )
        #expect(list.section(at: 1) == nil)
        #expect(list.section(at: 2) == .minimized)
    }

    @Test("the strip and its counts leave it out, at rest and re-read")
    func outsideTheStrip() {
        let first = snapshot([
            row(1, pid: 10, "Page"),
            row(2, pid: 10, "Video", extra: true),
            row(3, pid: 20, "Video", extra: true),
        ])
        var list = JumpList(snapshot: first)
        #expect(first.apps.map(\.pid) == [10])
        #expect(list.windowCount(of: first.apps[0]) == 1)
        list.refresh(first, candidates: [])
        #expect(list.snapshot.apps.map(\.pid) == [10])
        list.pickTile(1)
        #expect(ids(list) == [.window(WindowID(1))])
    }

    /// A normal window that needs a query, and an extra one that
    /// does not: what a row is and when it is listed are two answers.
    @Test("each reader asks its own flag of the two")
    func fieldsAreApart() {
        let first = snapshot([
            row(1, pid: 10, "video", extra: true, needsQuery: false),
            row(2, pid: 20, "video", needsQuery: true),
            row(3, pid: 30, "video"),
        ])
        var list = JumpList(snapshot: first)
        // Listing, tiles and counts ask whether it needs a query.
        #expect(ids(list) == [3, 1].map { .window(WindowID($0)) })
        #expect(first.apps.map(\.pid) == [10, 30])
        #expect(list.windowCount(of: first.apps[0]) == 1)
        // Order asks what it is.
        list.setQuery("video")
        #expect(ids(list) == [2, 3, 1].map { .window(WindowID($0)) })
    }

    @Test("a re-read drops the tile of an app left with one alone")
    func refreshDropsTheTile() {
        let page = row(1, pid: 10, "Page")
        let video = row(2, pid: 10, "Video", extra: true)
        let other = row(3, pid: 20, "Other")
        var list = JumpList(snapshot: snapshot([page, video, other]))
        list.refresh(
            snapshot([page, video, other]).refreshed(
                by: snapshot([video, other])
            ),
            candidates: []
        )
        #expect(list.snapshot.apps.map(\.pid) == [20])
        #expect(ids(list) == [.window(WindowID(3))])
        list.setQuery("video")
        #expect(ids(list) == [.window(WindowID(2))])
    }

    @Test("a re-read adds one for a query alone")
    func refreshAddsForAQuery() {
        let page = row(1, pid: 10, "Page")
        let video = row(2, pid: 20, "Video", extra: true)
        let again = snapshot([page]).refreshed(by: snapshot([page, video]))
        var list = JumpList(snapshot: again)
        #expect(again.apps.map(\.pid) == [10])
        #expect(ids(list) == [.window(WindowID(1))])
        list.setQuery("video")
        #expect(ids(list) == [.window(WindowID(2))])
    }

    /// With no last-used window the opener takes row 1, never an
    /// extra window's.
    @Test("the last-app opener passes over an extra window")
    func lastAppFallback() {
        var list = JumpList(
            snapshot: snapshot([
                row(
                    1,
                    pid: 10,
                    "Video",
                    status: .minimized,
                    extra: true,
                    needsQuery: false
                ),
                row(2, pid: 20, "Page", status: .minimized),
            ])
        )
        list.pickLastApp()
        #expect(ids(list) == [.window(WindowID(2))])
    }

    @Test("the current window keeps its app's tile")
    func yoursKeepsItsTile() {
        let mine = row(1, pid: 10, "Video", extra: true)
        let first = snapshot([row(2, pid: 20, "Page")], yours: mine)
        #expect(first.apps.map(\.pid) == [10, 20])
        #expect(first.refreshed(by: first).apps.map(\.pid) == [10, 20])
    }

    @Test("a list of nothing but such rows says there are no windows")
    func emptyAtRest() {
        LocalizationManager.shared.select("en")
        // The second is a normal window that needs a query.
        for extra in [true, false] {
            let video = row(
                1,
                pid: 10,
                "Video",
                extra: extra,
                needsQuery: true
            )
            let model = JumpModel(
                snapshot: snapshot([video]),
                icons: [:],
                rowCap: 6
            )
            #expect(model.list.selection == nil)
            #expect(model.emptyText == "No other windows")
        }
    }

    @Test("its app's row never says the app has no windows")
    func applicationsRowSpoken() {
        LocalizationManager.shared.select("en")
        let running = [
            JumpRunningApp(
                bundleID: "a.zen",
                name: "Zen",
                listed: false,
                hasExtraWindow: true
            )
        ]
        let rows = JumpAppCandidate.build(
            installed: [],
            running: running,
            own: nil
        )
        #expect(rows.map(JumpAppText.spoken) == ["Zen, application, open"])
        #expect(rows.map(JumpAppText.state) == ["Reopen"])
    }

    @Test("a refused Move here says so once, not “Can't move here” twice")
    func refusalWords() {
        LocalizationManager.shared.select("en")
        #expect(JumpRowText.refusal(.extraWindow) == "Can't be moved")
        #expect(
            JumpRowText.moveRefusedSpoken(.extraWindow) == "Can't be moved"
        )
        #expect(DesktopsText.moveRefusal(.extraWindow) == "Can't be moved")
    }
}
