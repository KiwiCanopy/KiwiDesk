import SwiftUI

@testable import KiwiDesk

/// The Space overview's pins (#4528).
extension SettingsThemeTokenTests {
    static let overviewPins: [Pin] = [
        Pin(
            "overviewGround",
            0xF1_F3_ED,
            0x12_25_1A,
            SettingsTheme.overviewGround
        ),
        Pin(
            "overviewEdge",
            0x12_25_1A,
            0xE6_EC_E6,
            SettingsTheme.overviewEdge,
            lightAlpha: 0.18,
            darkAlpha: 0.22
        ),
        Pin(
            "overviewStrongEdge",
            0x12_25_1A,
            0xE6_EC_E6,
            SettingsTheme.overviewStrongEdge
        ),
        Pin(
            "overviewPanel",
            0xFF_FF_FF,
            0x1E_34_27,
            SettingsTheme.overviewPanel
        ),
        Pin(
            "overviewPanelEdge",
            0x12_25_1A,
            0xE6_EC_E6,
            SettingsTheme.overviewPanelEdge,
            lightAlpha: 0.50,
            darkAlpha: 0.45
        ),
        Pin(
            "overviewHover",
            0x64_72_6A,
            0xE6_EC_E6,
            SettingsTheme.overviewHover
        ),
        Pin(
            "overviewRingGap",
            0xFF_FF_FF,
            0x08_12_0C,
            SettingsTheme.overviewRingGap
        ),
    ]
}
