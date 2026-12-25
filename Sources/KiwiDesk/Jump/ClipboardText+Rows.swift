import Foundation
import KiwiDeskCore

/// An item's row in words (#4167): its title, its date and what
/// VoiceOver says of it.
extension ClipboardText {
    /// A row's first line. `detail` stands after it in secondary ink.
    struct Title: Equatable {
        var text: String
        /// What the query found in `text`.
        var range: Range<String.Index>?
        var detail: String?
    }

    static func title(_ row: ClipboardListState.Row) -> Title {
        let item = row.item
        switch item.kind {
        case .image: return Title(text: image)
        case .files: return files(row)
        case .text:
            if let match = row.match, match.place == .text {
                return Title(text: match.text, range: match.range)
            }
            let text = item.preview ?? ""
            let isBlank = text.allSatisfy(\.isWhitespace)
            return Title(text: isBlank ? blank : text)
        }
    }

    /// Several files are named by the first, or by the one found.
    private static func files(_ row: ClipboardListState.Row) -> Title {
        let files = row.item.files
        var title: Title
        var url = files.first
        if let match = row.match, case .file(let place) = match.place {
            title = Title(text: match.text, range: match.range)
            if files.indices.contains(place) { url = files[place] }
        } else {
            title = Title(text: url?.lastPathComponent ?? "")
        }
        guard files.count > 1 else {
            title.detail = url?.deletingLastPathComponent().lastPathComponent
            return title
        }
        let name = title.text
        title.text = Self.files(name, more: files.count - 1)
        title.range = title.range.flatMap {
            moved($0, of: name, into: title.text)
        }
        return title
    }

    /// `range` of `name` where `text`, a translated frame, holds it.
    private static func moved(
        _ range: Range<String.Index>,
        of name: String,
        into text: String
    ) -> Range<String.Index>? {
        guard let place = text.range(of: name) else { return nil }
        let inner = NSRange(range, in: name)
        let start = NSRange(place, in: text).location
        return Range(
            NSRange(location: start + inner.location, length: inner.length),
            in: text
        )
    }

    // MARK: Dates

    /// The day is in the heading, so Today and Yesterday give the
    /// time; a favorite's heading does not say, so its row does.
    static func date(
        _ row: ClipboardListState.Row,
        now: Date,
        calendar: Calendar
    ) -> String {
        let item = row.item
        let day =
            row.group == .favorites
            ? day(of: item.date, now: now, calendar: calendar) : row.group
        switch day {
        case .today: return format(item.date, "jm", calendar)
        case .yesterday:
            return row.group == .favorites
                ? heading(.yesterday) : format(item.date, "jm", calendar)
        case .earlier, .favorites:
            let year = calendar.isDate(
                item.date,
                equalTo: now,
                toGranularity: .year
            )
            return format(item.date, year ? "MMMd" : "yMMMd", calendar)
        }
    }

    private static func day(
        of date: Date,
        now: Date,
        calendar: Calendar
    ) -> ClipboardGroup {
        let today = calendar.startOfDay(for: now)
        if date >= today { return .today }
        let before = calendar.date(byAdding: .day, value: -1, to: today)
        return date >= before ?? today ? .yesterday : .earlier
    }

    private static func format(
        _ date: Date,
        _ template: String,
        _ calendar: Calendar
    ) -> String {
        let formatter = formatter(calendar)
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    /// The date in full, for the tooltip and VoiceOver.
    static func fullDate(_ date: Date, calendar: Calendar) -> String {
        let formatter = formatter(calendar)
        formatter.formattingContext = .middleOfSentence
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private static func formatter(_ calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        // The language KiwiDesk speaks, on the user's own clock.
        let system = calendar.locale ?? .current
        let spoken = Locale.Language.Components(
            identifier: LocalizationManager.shared.effectiveLocale ?? "en"
        )
        var parts = Locale.Components(locale: system)
        parts.languageComponents.languageCode = spoken.languageCode
        parts.languageComponents.script = spoken.script
        parts.hourCycle = system.hourCycle
        formatter.locale = Locale(components: parts)
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        return formatter
    }

    // MARK: VoiceOver

    /// "Favorite, Shopping list, text, from Safari, today at 14:32".
    static func spoken(
        _ row: ClipboardListState.Row,
        app: String?,
        calendar: Calendar = .current
    ) -> String {
        let item = row.item
        var parts: [String] = []
        if item.isFavorite {
            parts.append(L("clipboard.spoken.favorite", "Favorite"))
        }
        switch item.kind {
        case .image: parts.append(L("clipboard.spoken.image", "image"))
        case .text:
            parts.append(title(row).text)
            parts.append(L("clipboard.spoken.text", "text"))
        case .files:
            parts.append(title(row).text)
            parts.append(
                item.files.count == 1
                    ? L("clipboard.spoken.file", "file")
                    : L(
                        "clipboard.spoken.files",
                        "files: %1$d",
                        item.files.count
                    )
            )
        }
        if let app {
            parts.append(L("clipboard.spoken.app", "from %1$@", app))
        }
        parts.append(fullDate(item.date, calendar: calendar))
        return parts.joined(separator: ", ")
    }
}
