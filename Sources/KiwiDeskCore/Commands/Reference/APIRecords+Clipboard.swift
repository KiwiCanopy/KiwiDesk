import Foundation

/// The clipboard history's verbs (#4167). Each that deletes says so:
/// an agent reads the summary before it asks the user.
extension APIReference {
    static let clipboardRecords: [String: APIRecord] = [
        "switch_history": APIRecord(
            "Turns the clipboard history on or off; off deletes it "
                + "whole, favorites and key included.",
            .boolean("enabled")
        ),
        "clear_history": APIRecord(
            "Deletes a range of the clipboard history for good; "
                + "custom takes two days, YYYY-MM-DD.",
            .choice("range", ClipboardClearSpan.self),
            .boolean("include_favorites", optional: true),
            .text("from", optional: true),
            .text("to", optional: true)
        ),
        "set_remove_after": APIRecord(
            "Sets how long the clipboard history keeps items; a "
                + "shorter time deletes the older ones.",
            .choice("time", ClipboardSettings.RemoveAfter.self)
        ),
        "set_history_limit": APIRecord(
            "Sets the clipboard history's size, 0 for no limit; a "
                + "smaller one deletes the oldest items.",
            .integer("megabytes")
        ),
        "set_skip_larger_than": APIRecord(
            "Sets the largest copy the clipboard history keeps, 0 for "
                + "any size.",
            .integer("megabytes")
        ),
        "set_merge_within": APIRecord(
            "Sets how soon a copy that extends or trims the newest "
                + "item replaces it, 0 for never.",
            .integer("seconds")
        ),
        "set_skip_apps": APIRecord(
            "Replaces the apps whose copies the clipboard history "
                + "leaves out; none clears the list.",
            .text("app", optional: true)
        ),
        "set_record_remote_copies": APIRecord(
            "Keeps copies from your other Apple devices or leaves "
                + "them out; on by default.",
            .boolean("enabled")
        ),
        "use_default_settings": APIRecord(
            "Replaces clipboard settings that can't be read; the "
                + "defaults may delete older items."
        ),
        "retry": APIRecord(
            "Tries again to open the clipboard history; macOS may ask "
                + "for the keychain password."
        ),
        "current": APIRecord(
            "Reports whether the clipboard history records, why not, "
                + "its settings and the last clear."
        ),
    ]
}
