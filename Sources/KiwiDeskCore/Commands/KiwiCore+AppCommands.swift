import Foundation

/// The GUI's answer to `quit_kiwidesk` (#4365); Core words it.
public enum QuitAnswer {
    /// Nothing asks; the act quits KiwiDesk.
    case ready(@MainActor () -> Void)
    case unsavedDraft
    /// No app to quit, as in a test.
    case unavailable
}

/// The verbs that act on KiwiDesk the app and on none of its windows
/// (#4364): what its menu and the General page do.
extension KiwiCore {
    static func isAppCommand(_ command: String) -> Bool {
        appCommands.contains(command)
    }

    private static let appCommands: Set<String> = [
        "open_settings", "open_whats_new", "check_for_updates",
        "open_config_issues", openTourCommand, reportProblemCommand,
        quitKiwiDeskCommand, exportLogCommand, setLanguageCommand,
        setAppAppearanceCommand, setOpenAtLoginCommand,
        setAutoInstallCommand, shiftScreensCommand,
        adoptConfigCommand,
    ]

    func appCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "open_settings":
            return openSettings(args)
        case "open_whats_new":
            return openWhatsNew(args)
        case "check_for_updates":
            return checkForUpdates()
        case "open_config_issues":
            uiBridge.onOpenConfigIssues()
            return .ok()
        case Self.openTourCommand:
            uiBridge.onOpenTour()
            return .ok()
        case Self.reportProblemCommand:
            uiBridge.onReportProblem(problemReport.formURL)
            return .ok()
        case Self.quitKiwiDeskCommand:
            return quitKiwiDesk()
        case Self.exportLogCommand:
            return runExportLog(args)
        case Self.setLanguageCommand:
            return setLanguage(args)
        case Self.setAppAppearanceCommand:
            return setAppAppearance(args)
        case Self.setOpenAtLoginCommand:
            return setOpenAtLogin(args)
        case Self.setAutoInstallCommand:
            return setAutoInstall(args)
        case Self.shiftScreensCommand:
            return shiftScreens()
        case Self.adoptConfigCommand:
            return runAdoptConfig()
        default:
            return .fail("unknown command: \(command)")
        }
    }

    nonisolated static let openTourCommand = "open_tour"
    nonisolated static let reportProblemCommand = "report_problem"
    nonisolated static let quitKiwiDeskCommand = "quit_kiwidesk"

    /// `open_settings [page]`: the GUI's own window; names no
    /// tracked window (#4184).
    private func openSettings(_ args: [JSONValue]) -> CommandResponse {
        var page: SettingsPage?
        if let named = args.first {
            page = named.stringValue.flatMap(SettingsPage.init)
            guard page != nil else { return .expected(SettingsPage.self) }
        }
        guard uiBridge.onOpenSettings(page) else {
            return .fail(
                "Settings hides that page while it edits a profile "
                    + "that is not active"
            )
        }
        return .ok()
    }

    /// Answers first: the quit runs once the socket sent the reply.
    private func quitKiwiDesk() -> CommandResponse {
        switch uiBridge.onQuitKiwidesk() {
        case .ready(let quit):
            afterReply(quit)
            return .ok(.object(["result": .string("quitting")]))
        case .unsavedDraft:
            return .fail(Self.unsavedDraft)
        case .unavailable:
            return .fail("this copy cannot be quit by a command")
        }
    }
}
