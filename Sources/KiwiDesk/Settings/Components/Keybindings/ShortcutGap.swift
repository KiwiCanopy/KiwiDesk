import KiwiDeskCore

/// Why a shortcut row does nothing right now. Its shortcut stays
/// recorded and can be cleared.
@MainActor
enum ShortcutGap: CaseIterable {
    /// The Desktop is on no screen; the row works once it is back.
    case away
    /// KiwiDesk moves no window between Desktops on this macOS
    /// (#3931).
    case noMoves
    /// One area is connected, and a lineup needs two (#4234).
    case oneArea
    /// Several identical screens, which read as one area.
    case sameScreens

    init?(_ reason: LineupsGates.InertReason?) {
        switch reason {
        case .oneArea?: self = .oneArea
        case .sameScreens?: self = .sameScreens
        case .luaOwned?, .noLayoutHere?, nil: return nil
        }
    }

    /// The live engine's answer, which KiwiHub reads.
    init?(_ refusal: NewLineupRefusal?) {
        switch refusal {
        case .oneArea?: self = .oneArea
        case .sameScreens?: self = .sameScreens
        case .configLoading?, .noArrangement?, nil: return nil
        }
    }

    /// Whether an action picker leaves the row out: a Desktop that is
    /// gone. A lineup reason only describes the screens connected now.
    var hidesFromPickers: Bool {
        switch self {
        case .away, .noMoves: return true
        case .oneArea, .sameScreens: return false
        }
    }

    /// VoiceOver's hint on the row.
    var hint: String {
        switch self {
        case .away:
            return L(
                "keybinding.desktop_away.axhint",
                "Not connected right now."
            )
        case .noMoves: return DesktopsText.noDesktopBridge
        case .oneArea, .sameScreens: return caption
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
        case .oneArea:
            return LineupsGateHelp.sentence(
                for: .oneArea,
                link: SettingsDestination.screens.title
            )
        case .sameScreens:
            return LineupsGateHelp.sentence(for: .sameScreens)
        }
    }

    /// One line per reason among `gaps`, in Settings and the
    /// Shortcuts sheet alike; nil with none.
    static func caption(for gaps: [ShortcutGap]) -> String? {
        let lines = allCases.filter(gaps.contains).map(\.caption)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}
