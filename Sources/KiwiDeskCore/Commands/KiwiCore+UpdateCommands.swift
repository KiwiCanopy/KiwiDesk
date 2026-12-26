import Foundation

/// What `open_whats_new` brought forward (#4185): a waiting update
/// offer and owed notes outrank the release asked for (#1542).
public enum WhatsNewFront: String, Equatable, Sendable {
    case release
    case owedNotes = "owed_notes"
    case updateOffer = "update_offer"
}

/// The GUI's answer to `open_whats_new` (#4185); Core words it.
public enum WhatsNewAnswer: Equatable, Sendable {
    case opened(WhatsNewFront)
    /// The release menu does not list the version asked for.
    case unknownVersion
    /// No feed is cached to judge a version against; a read began.
    case notesNotLoaded
    /// No What's new in this copy, or no GUI wired.
    case unavailable
}

/// The GUI's answer to `check_for_updates` (#4185); Core words it.
public enum UpdateCheckAnswer: Equatable, Sendable {
    case started
    /// The update window came forward instead, reopened if it was
    /// closed on a held update.
    case fronted
    /// No check can start and there is no update window to show.
    case busy
    /// A package manager installs this copy's updates (#2909).
    case managed(by: String)
    /// No update channel, or no GUI wired.
    case unavailable
}

extension KiwiCore {
    /// `open_whats_new [version]` (#4185).
    func openWhatsNew(_ args: [JSONValue]) -> CommandResponse {
        let version = args.first?.stringValue
        if !args.isEmpty, version?.isEmpty ?? true {
            return .fail("open_whats_new takes a version string")
        }
        switch uiBridge.onOpenWhatsNew(version) {
        case .opened(let front):
            return .ok(.object(["front": .string(front.rawValue)]))
        case .unknownVersion:
            return .fail(
                "\(version ?? "") is not a release What's new lists"
            )
        case .notesNotLoaded:
            return .fail(
                "no release notes are loaded yet; "
                    + "they are being read now, so try again once they arrive"
            )
        case .unavailable:
            return .fail("What's new is not available in this copy")
        }
    }

    /// `check_for_updates` (#4185): the update window's own check;
    /// installing stays on that window.
    func checkForUpdates() -> CommandResponse {
        switch uiBridge.onCheckForUpdates() {
        case .started:
            return .ok(.object(["result": .string("checking")]))
        case .fronted:
            return .ok(.object(["result": .string("window_fronted")]))
        case .busy:
            return .fail("an update check is already running")
        case .managed(let manager):
            return .fail(
                "\(manager) installs this copy's updates, so update "
                    + "KiwiDesk through \(manager)"
            )
        case .unavailable:
            return .fail("updates are not available in this copy")
        }
    }
}
