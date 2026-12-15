import KiwiDeskCore

/// Why a bound Desktop row does nothing right now. Its shortcut
/// stays recorded and can be cleared.
@MainActor
enum DesktopGap: CaseIterable {
    /// The Desktop is on no screen; the row works once it is back.
    case away
    /// KiwiDesk moves no window between Desktops on this macOS
    /// (#3931).
    case noMoves

    /// VoiceOver's hint on the row.
    var hint: String {
        switch self {
        case .away:
            return L(
                "keybinding.desktop_away.axhint",
                "Not connected right now."
            )
        case .noMoves: return DesktopsText.noDesktopBridge
        }
    }

    /// The caption over the dimmed rows.
    private var caption: String {
        switch self {
        case .away:
            return L(
                "shortcuts.desktop_away",
                "Dimmed rows target a Desktop that isn't on any "
                    + "screen right now. Their shortcuts stay "
                    + "recorded and work again when it comes back."
            )
        case .noMoves: return DesktopsText.noDesktopBridge
        }
    }

    /// One line per reason among `gaps`, in Settings and the
    /// Shortcuts sheet alike; nil with none.
    static func caption(for gaps: [DesktopGap]) -> String? {
        let lines = allCases.filter(gaps.contains).map(\.caption)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}
