/// Screens: space placement pins and fingerprints.

enum ScreensKey: String, CaseIterable, Hashable {
    case spacePins = "config.spacePins[space]"
    /// A screen's split into areas (#3517), stored per profile.
    case displayAreas = "settings.displayAreas[screen]"
    /// The Spaces no pin places, which follow the main screen
    /// (#3805): the Follows main strip's chips.
    case followsMain = "(state) monitors.follows_main"
    case orphanPinClear = "(action) monitors.orphan_pin.clear"
    case fingerprints = "(readonly) monitors.fingerprints"
    case placementUnavailable = "(state) monitors.placementUnavailable"
    /// The draft's renumber of the connected screens (#3647).
    case screenNumbers = "(state) monitors.screen_numbers"
    /// This Mac's default profile for the connected count (#3648),
    /// per Mac and written at once.
    case defaultProfile = "(action) screens.default_profile"
}

extension ScreensKey {
    var placement: SettingPlacement {
        switch self {
        case .spacePins, .followsMain, .displayAreas, .screenNumbers:
            // Ungated: picture availability is governed by the banner gate
            // (#678).
            return .row(.screens, .spacePlacement, .atRest)
        case .orphanPinClear:
            return .row(
                .screens,
                .pinnedToDisconnectedScreens,
                .atRest,
                gate: .runtime(.orphanPinsExist)
            )
        case .fingerprints:
            return .row(.screens, .screenFingerprints, .showMore)
        case .defaultProfile:
            return .row(.screens, .newScreens, .atRest)
        case .placementUnavailable:
            return .row(
                .screens,
                .spacePlacement,
                .atRest,
                gate: .runtime(.screensDisconnected)
            )
        }
    }
}

extension ScreensKey {
    var text: SettingRowText {
        switch self {
        case .spacePins:
            return .dynamic
        // Search's way to the split editor, which shows only once a
        // screen is selected (#3616).
        case .displayAreas:
            return .text("monitors.areas.label")
        case .followsMain:
            return .text("monitor_card.follows_main")
        case .screenNumbers:
            return .text("monitor_card.number.ax")
        case .orphanPinClear:
            return .text("monitors.follow_main.label")
        // Its label names the connected count (#3648).
        case .defaultProfile:
            return .dynamic
        case .fingerprints:
            return .text(
                "monitors.advanced.title",
                caption: "monitors.advanced.caption"
            )
        case .placementUnavailable:
            return .text(
                "monitors.not_connected",
                caption: "monitors.not_connected.caption"
            )
        }
    }
}
