import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Jump to window's list state (#1875 ▸ Ruling — keys): row 1 is
/// preselected, the focused window being left out of the rows by
/// Core (owner, 2026-10-12); the selection never
/// wraps; ⌘ numbers run by result across the Hidden header.
@Suite("Jump to window list")
struct JumpListTests {
    static func row(
        _ id: UInt32,
        _ app: String,
        _ title: String = "",
        space: SpaceID? = "1",
        status: JumpEntry.Status = .shown,
        hidden: Bool = false
    ) -> JumpEntry {
        JumpEntry(
            target: hidden
                ? .hiddenApp(pid_t(id)) : .window(WindowID(id)),
            pid: pid_t(id),
            app: app,
            title: title,
            space: hidden ? nil : space,
            spaceIcon: nil,
            status: status
        )
    }

    private func list(
        _ entries: [JumpEntry],
        here: SpaceID? = "1"
    ) -> JumpList {
        JumpList(
            snapshot: JumpSnapshot(
                entries: entries,
                here: here,
                hereIcon: nil
            )
        )
    }

    private var three: [JumpEntry] {
        [
            Self.row(1, "Ghostty", "~/Desktop"),
            Self.row(2, "Zen Browser", "Ghostty good points"),
            Self.row(3, "Mail", "Inbox"),
        ]
    }

    @Test("row 1 is preselected, typed or not")
    func preselection() {
        var list = list(three)
        #expect(list.selection == 0)
        list.setQuery("m")
        #expect(list.selection == 0)
        #expect(list.selected?.entry.app == "Mail")
        list.setQuery("")
        #expect(list.selection == 0)
        #expect(self.list([Self.row(1, "Mail")]).selection == 0)
        #expect(self.list([]).selection == nil)
        list.setQuery("nothing matches this")
        #expect(list.selection == nil)
        #expect(list.selected == nil)
    }

    @Test("a step one past an end wraps; a page never does")
    func wrapsAtTheEnds() {
        var list = list(three)
        list.step(-1, wrap: true)
        #expect(list.selection == 2)
        list.step(1, wrap: true)
        #expect(list.selection == 0)
        list.step(-6, wrap: true)
        #expect(list.selection == 0)
        list.step(6, wrap: true)
        #expect(list.selection == 2)
    }

    @Test("without the wrap the selection clamps at both ends")
    func noWrap() {
        var list = list(three)
        list.step(-1)
        list.step(-1)
        #expect(list.selection == 0)
        list.step(5)
        #expect(list.selection == 2)
        list.step(1)
        #expect(list.selection == 2)
    }

    @Test("⌘ numbers name the first nine results, by result")
    func numbering() {
        let entries = (1...11).map { Self.row(UInt32($0), "App \($0)") }
        let list = list(entries)
        #expect(JumpList.number(ofRow: 0) == 1)
        #expect(JumpList.number(ofRow: 8) == 9)
        #expect(JumpList.number(ofRow: 9) == nil)
        #expect(list.row(ofDigit: 0) == 0)
        #expect(list.row(ofDigit: 8) == 8)
        #expect(list.row(ofDigit: 9) == nil)
        #expect(self.list(three).row(ofDigit: 3) == nil)
    }

    @Test("a hidden app among the first nine takes its number")
    func hiddenRowsAreNumbered() {
        let entries = three + [Self.row(9, "Spotify", hidden: true)]
        let list = list(entries)
        #expect(list.hiddenStart == 3)
        #expect(list.row(ofDigit: 3) == 3)
        #expect(list.results[3].entry.isHiddenApp)
        #expect(self.list(three).hiddenStart == nil)
    }

    /// Minimized windows sit under their own header, as hidden
    /// apps do (owner eyeball, 2026-10-12); a list without either
    /// draws none.
    @Test("minimized windows and hidden apps each take a section")
    func sections() {
        let entries =
            three + [
                Self.row(7, "Notes", status: .minimized),
                Self.row(8, "Mail", status: .minimized),
                Self.row(9, "Spotify", hidden: true),
            ]
        let list = list(entries)
        #expect(list.minimizedStart == 3)
        #expect(list.section(at: 3) == .minimized)
        #expect(list.section(at: 4) == nil)
        #expect(list.section(at: 5) == .hidden)
        #expect(list.sectionCount == 2)
        #expect(self.list(three).sectionCount == 0)
    }

    /// #2103 ruling 36: the rows of apps a lens keeps out sit under
    /// one "Other apps" header, which takes no Minimized or Hidden
    /// header of its own.
    @Test("a lens's other apps take one section after its own")
    @MainActor
    func otherApps() {
        LocalizationManager.shared.select("en")
        let entries = [
            Self.row(1, "Notes"),
            Self.row(2, "Notes", status: .minimized),
            JumpEntry(
                target: .window(WindowID(3)),
                pid: 3,
                app: "Mail",
                title: "",
                space: "1",
                spaceIcon: nil,
                status: .minimized,
                isOtherApp: true
            ),
            JumpEntry(
                target: .hiddenApp(4),
                pid: 4,
                app: "Spotify",
                title: "",
                space: nil,
                spaceIcon: nil,
                status: .shown,
                isOtherApp: true
            ),
        ]
        let list = list(entries)
        #expect(list.section(at: 1) == .minimized)
        #expect(list.section(at: 2) == .otherApps)
        #expect(list.section(at: 3) == nil)
        #expect(list.hiddenStart == nil)
        #expect(list.sectionCount == 2)
        #expect(JumpRowText.header(.otherApps) == "Other apps")
    }
}
