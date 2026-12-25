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

    /// No profile or Standard is live to make a temporary Space in.
    case noProfile
    /// The KiwiHub side it opens is off (#4166).
    case sideOff

    /// A config load is over before a row is read.
    init?(_ refusal: NewLineupRefusal?) {
        switch refusal {
        case .oneArea?: self = .oneArea
        case .sameScreens?: self = .sameScreens
        case .noArrangement?: self = .noProfile
        case .configLoading?, nil: return nil
        }
    }

    /// Whether an action picker leaves the row out: a Desktop that is
    /// gone. A lineup reason only describes the screens connected now.
    var hidesFromPickers: Bool {
        switch self {
        case .away, .noMoves: return true
        case .oneArea, .sameScreens, .noProfile, .sideOff: return false
        }
    }

    /// Whether a linked note under the rows says it instead of the
    /// caption over them (`KiwiHubSideOffNote`).
    var drawsLinkedNote: Bool {
        switch self {
        case .sideOff: return true
        case .away, .noMoves, .oneArea, .sameScreens, .noProfile:
            return false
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
        case .oneArea, .sameScreens, .noProfile, .sideOff: return caption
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
        case .noProfile:
            return L(
                "keybinding.new_lineup.no_profile",
                "A new lineup needs a profile."
            )
        case .sideOff:
            return KiwiHubSideWords.offIn(
                SettingsDestination.kiwiHub.title
            )
        }
    }

    /// One line per reason among `gaps` that draws no note of its
    /// own, in Settings and the Shortcuts sheet alike; nil with none.
    static func caption(for gaps: [ShortcutGap]) -> String? {
        let lines = allCases.filter {
            gaps.contains($0) && !$0.drawsLinkedNote
        }.map(\.caption)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}
