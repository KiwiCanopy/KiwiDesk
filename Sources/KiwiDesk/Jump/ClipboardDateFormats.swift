import Foundation
import KiwiDeskCore

/// The Clipboard side's date formatters, one per wording, since every
/// row asks for its date on each redraw (#4347). It keeps formatters
/// alone, never a string: "Today" ends at midnight.
@MainActor
enum ClipboardDateFormats {
    enum Style: Hashable {
        /// The date in full, "today at 14:32".
        case full
        /// A date format template, as `DateFormatter` reads it.
        case template(String)
    }

    private struct Key: Hashable {
        let language: String
        let hourCycle: Locale.HourCycle
        /// Holds its time zone too.
        let calendar: Calendar
        let style: Style
    }

    private static var kept: [Key: DateFormatter] = [:]

    #if DEBUG
        /// Tests only.
        static var builtForTesting = 0
    #endif

    /// KiwiDesk's language words and orders the date; the Mac says
    /// only whether its clock counts to 12 or 24.
    static func formatter(
        _ style: Style,
        _ calendar: Calendar
    ) -> DateFormatter {
        let key = Key(
            language: LocalizationManager.shared.effectiveLocale ?? "en",
            hourCycle: (calendar.locale ?? .current).hourCycle,
            calendar: calendar,
            style: style
        )
        if let formatter = kept[key] { return formatter }
        let formatter = build(key)
        kept[key] = formatter
        return formatter
    }

    private static func build(_ key: Key) -> DateFormatter {
        #if DEBUG
            builtForTesting += 1
        #endif
        let formatter = DateFormatter()
        var parts = Locale.Components(identifier: key.language)
        parts.hourCycle = key.hourCycle
        formatter.locale = Locale(components: parts)
        formatter.calendar = key.calendar
        formatter.timeZone = key.calendar.timeZone
        switch key.style {
        case .full:
            formatter.formattingContext = .middleOfSentence
            formatter.doesRelativeDateFormatting = true
            formatter.dateStyle = .long
            formatter.timeStyle = .short
        case .template(let template):
            formatter.setLocalizedDateFormatFromTemplate(template)
        }
        return formatter
    }
}
