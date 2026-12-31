import Foundation

/// What "Report a problem" hands the bug form and the log export
/// (#3214): the short facts a report turns on, under the form's
/// own field ids (`bug_report.yml`) and as the exported file's
/// header. English throughout, since a maintainer reads both.
public struct ProblemReport: Sendable, Equatable {
    /// The issue form a report opens.
    public static let form = URL(
        string: "https://github.com/KiwiCanopy/KiwiDesk/issues/new"
    )!

    public var version: String
    public var macOS: String
    public var screens: Int
    public var separateSpaces: Bool

    public init(
        version: String,
        macOS: String,
        screens: Int,
        separateSpaces: Bool
    ) {
        self.version = version
        self.macOS = macOS
        self.screens = screens
        self.separateSpaces = separateSpaces
    }

    /// The screen count and the Desktop mode, one line each.
    var deskLines: [String] {
        [
            "Screens: \(screens)",
            "Displays have separate Spaces: "
                + (separateSpaces ? "on" : "off"),
        ]
    }

    /// The line under the facts once a log is saved.
    static let logLine = "Drag the log you just saved into this field."

    /// The form's address with the facts filled in. Settings never
    /// ride here: the form is public and they name apps and paths.
    public var formURL: URL { formURL(logSaved: false) }

    /// The same, asking for the log the user just saved where the
    /// drag lands (#3544); its place was the user's own pick.
    public func formURL(logSaved: Bool) -> URL {
        var context = deskLines
        if logSaved {
            context.append(Self.logLine)
        }
        var parts = URLComponents(
            url: Self.form,
            resolvingAgainstBaseURL: false
        )!
        parts.queryItems = [
            URLQueryItem(name: "template", value: "bug_report.yml"),
            URLQueryItem(name: "kiwidesk_version", value: version),
            URLQueryItem(name: "macos_version", value: macOS),
            URLQueryItem(
                name: "extra_context",
                value: context.joined(separator: "\n")
            ),
        ]
        // `+` reads as a space in a form query.
        parts.percentEncodedQuery = parts.percentEncodedQuery?
            .replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }

    /// The exported log's header: the facts, what the list leaves
    /// out, each Space's layout, then `changedSettings` as the
    /// caller admits them, ended by a blank line so the log's own
    /// column header follows apart.
    public func logHeader(
        spaceLayouts: [String],
        changedSettings: [String]
    ) -> String {
        let lines =
            ["KiwiDesk \(version)", "macOS \(macOS)"] + deskLines
            + [Self.namesNote]
            + ["Space layouts:"] + Self.indented(spaceLayouts)
            + ["Settings changed from the defaults:"]
            + Self.indented(changedSettings)
        return lines.joined(separator: "\n") + "\n\n"
    }

    /// Speaks for the list alone: the log lines below keep the names
    /// they were written with (#4538).
    static let namesNote = """
        To protect your privacy, this list leaves out the names of \
        apps, windows and
        Spaces; the maintainer asks in the issue if one is needed. \
        The log lines below
        can still show names, so look through those lines before you \
        share this file.
        """

    private static func indented(_ lines: [String]) -> [String] {
        lines.isEmpty ? ["  (none)"] : lines.map { "  \($0)" }
    }
}
