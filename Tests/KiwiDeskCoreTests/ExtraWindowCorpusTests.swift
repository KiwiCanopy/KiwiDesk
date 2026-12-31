import Testing

@testable import KiwiDeskCore

/// Which real windows count (#4525): the recorded picture-in-picture
/// and mini-player windows and other titled standard ones, and none
/// of the recorded menus or popups. A new name here is a window
/// typing now finds; read its dump before listing it.
@Suite("Extra windows in the AX dump corpus (#4525)")
struct ExtraWindowCorpusTests {
    static let expected: Set<String> = [
        // Picture-in-picture and mini players.
        "brave_pip", "chrome_pip", "firefox_pip", "microsoft_edge_pip",
        "spotify_miniplayer", "zen_browser_pip",
        // Other extra windows with a title of their own.
        "1password_large_type_window", "1password_mini_window",
        "codex_pet_window", "ghostty_config_error", "macos_join_network",
        "nomachine_session_2", "nomachine_welcome_window_2",
        "outlook_reminder", "steam_1", "zebar",
    ]

    @Test("the corpus's extra windows are the listed ones")
    func listed() throws {
        var extra: Set<String> = []
        for dump in try AXDumpCorpusTests.corpus() {
            guard let verdict = dump.verdict.detection,
                dump.verdict.admission == .kept
            else { continue }
            let window = ManagedWindow(
                id: WindowID(1),
                pid: AXDump.foreignPID,
                appName: "",
                title: dump.title,
                isTransientOverlay: EventLoop.isOverlay(
                    verdict,
                    ownProcess: false,
                    structural: false
                ),
                subrole: dump.subrole
            )
            if window.isExtraWindow { extra.insert(dump.name) }
        }
        #expect(extra == Self.expected)
    }
}
