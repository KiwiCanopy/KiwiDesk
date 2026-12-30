import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An item in words (#4167).
@Suite("Clipboard words (#4167)")
@MainActor
struct ClipboardTextTests {
    private func row(
        _ item: ClipboardItem,
        _ match: ClipboardMatch? = nil
    ) throws -> ClipboardListState.Row {
        let state = ClipboardListState(
            items: [item],
            matches: match.map { [$0] },
            now: ClipboardSideRig.now,
            calendar: ClipboardSideRig.calendar
        )
        return try #require(state.rows.first)
    }

    private func match(
        _ item: ClipboardItem,
        _ place: ClipboardMatch.Place,
        _ text: String,
        _ found: String
    ) throws -> ClipboardMatch {
        ClipboardMatch(
            id: item.id,
            place: place,
            text: text,
            range: try #require(text.range(of: found))
        )
    }

    @Test("a text shows its line, the found part, or that it is blank")
    func texts() throws {
        LocalizationManager.shared.select("en")
        let item = ClipboardSideRig.item("Shopping list")
        #expect(ClipboardText.title(try row(item)).text == "Shopping list")
        let found = try match(item, .text, "… two kiwis", "kiwi")
        let title = ClipboardText.title(try row(item, found))
        #expect(title.text == "… two kiwis")
        #expect(title.range.map { String(title.text[$0]) } == "kiwi")
        // Found by its app: the row keeps its own line.
        let app = try match(item, .app, "Safari", "Saf")
        #expect(
            ClipboardText.title(try row(item, app)).text == "Shopping list"
        )
        let blank = ClipboardSideRig.item(" \u{00A0}")
        #expect(ClipboardText.title(try row(blank)).text == "Blank text")
    }

    @Test("files go by the first, or by the one found")
    func files() throws {
        LocalizationManager.shared.select("en")
        let one = ClipboardSideRig.item(
            kind: .files,
            files: ["/Users/k/Desktop/a.pdf"]
        )
        let single = ClipboardText.title(try row(one))
        #expect(single.text == "a.pdf")
        #expect(single.detail == "Desktop")
        let several = ClipboardSideRig.item(
            kind: .files,
            files: ["/x/a.pdf", "/x/kiwi.pdf", "/x/c.pdf"]
        )
        let first = ClipboardText.title(try row(several))
        #expect(first.text == "a.pdf and 2 more")
        #expect(first.detail == nil)
        let found = try match(several, .file(1), "kiwi.pdf", "wi.p")
        let title = ClipboardText.title(try row(several, found))
        #expect(title.text == "kiwi.pdf and 2 more")
        #expect(title.range.map { String(title.text[$0]) } == "wi.p")
    }

    private func date(_ item: ClipboardItem) throws -> String {
        ClipboardText.date(
            try row(item),
            now: ClipboardSideRig.now,
            calendar: ClipboardSideRig.calendar
        ).replacingOccurrences(of: "\u{202F}", with: " ")
    }

    @Test("a date says what its heading does not")
    func dates() throws {
        LocalizationManager.shared.select("en")
        let day: TimeInterval = 86_400
        #expect(try date(ClipboardSideRig.item(ago: 3_600)) == "2:00 PM")
        #expect(try date(ClipboardSideRig.item(ago: day)) == "3:00 PM")
        #expect(try date(ClipboardSideRig.item(ago: 9 * day)) == "Jan 10")
        #expect(
            try date(ClipboardSideRig.item(ago: 30 * day)) == "Dec 20, 2025"
        )
        #expect(
            try date(ClipboardSideRig.item(ago: day, favorite: true))
                == "Yesterday"
        )
        #expect(
            try date(ClipboardSideRig.item(ago: 9 * day, favorite: true))
                == "Jan 10"
        )
    }

    /// KiwiDesk in English on a German Mac: English words, 24 hours.
    @Test("a date speaks KiwiDesk's language on the system's clock")
    func dateLanguage() throws {
        LocalizationManager.shared.select("en")
        var german = ClipboardSideRig.calendar
        german.locale = Locale(identifier: "de_DE")
        let date = ClipboardSideRig.now
        let english = ClipboardText.fullDate(date, calendar: german)
        #expect(english == "January 19, 2026 at 15:00")
        let kept = try row(
            ClipboardSideRig.item(ago: 9 * 86_400, favorite: true)
        )
        let day = ClipboardText.date(kept, now: date, calendar: german)
        #expect(day == "Jan 10")
        LocalizationManager.shared.select("de")
        let words = ClipboardText.fullDate(date, calendar: german)
        #expect(words.contains("19. Januar 2026"))
        LocalizationManager.shared.select("en")
    }

    /// One formatter per wording, never one per row (#4347).
    @Test("two dates in one wording build one formatter")
    func formattersAreKept() {
        LocalizationManager.shared.select("en")
        var calendar = ClipboardSideRig.calendar
        // A time zone no other test asks for, so nothing is kept yet.
        calendar.timeZone = TimeZone(secondsFromGMT: 7 * 60)!
        let date = ClipboardSideRig.now
        let before = ClipboardDateFormats.builtForTesting
        func built() -> Int {
            ClipboardDateFormats.builtForTesting - before
        }
        let first = ClipboardText.fullDate(date, calendar: calendar)
        let second = ClipboardText.fullDate(
            date.addingTimeInterval(3_600),
            calendar: calendar
        )
        #expect(first.hasSuffix("3:07\u{202F}PM"))
        #expect(second.hasSuffix("4:07\u{202F}PM"))
        #expect(built() == 1)
        // The Mac's clock and its time zone each word it anew.
        calendar.locale = Locale(identifier: "de_DE")
        let day = ClipboardText.fullDate(date, calendar: calendar)
        #expect(day.hasSuffix("15:07"))
        #expect(built() == 2)
        calendar.timeZone = TimeZone(secondsFromGMT: 67 * 60)!
        let away = ClipboardText.fullDate(date, calendar: calendar)
        #expect(away.hasSuffix("16:07"))
        #expect(built() == 3)
    }

    @Test("VoiceOver hears the kind, the app and the date")
    func spoken() throws {
        LocalizationManager.shared.select("en")
        let words = ClipboardText.spoken(
            try row(ClipboardSideRig.item("Shopping list", favorite: true)),
            app: "Safari",
            calendar: ClipboardSideRig.calendar
        )
        #expect(
            words.hasPrefix("Favorite, Shopping list, text, from Safari, ")
        )
        let files = ClipboardText.spoken(
            try row(
                ClipboardSideRig.item(kind: .files, files: ["/x/a", "/x/b"])
            ),
            app: nil,
            calendar: ClipboardSideRig.calendar
        )
        #expect(files.hasPrefix("a and 1 more, files: 2, "))
    }

    @Test("a denied read is told ahead of a missing grant")
    func warnings() {
        LocalizationManager.shared.select("en")
        #expect(ClipboardText.warning(.recording, pastes: true) == nil)
        let denied = ClipboardText.warning(.readsDenied, pastes: false)
        #expect(denied?.contains("Paste from Other Apps") == true)
        #expect(
            ClipboardText.warning(.recording, pastes: false)?
                .contains("↩ copies instead") == true
        )
    }
}
