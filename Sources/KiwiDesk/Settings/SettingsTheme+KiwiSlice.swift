import SwiftUI

/// The kiwi slice that marks a favorite in KiwiHub (#4167). On the
/// selected row the flesh meets the accent, so rind, core and seeds
/// carry the mark there.
extension SettingsTheme {
    static let sliceRind = token(light: 0x5A_3A_1E, dark: 0x8A_5E_38)
    static let sliceFlesh = token(light: 0x8D_B3_54, dark: 0x9C_C2_4A)
    static let sliceCore = token(light: 0xF4_F7_DC, dark: 0xF4_F7_DC)
    static let sliceSeeds = token(light: 0x12_25_1A, dark: 0x12_25_1A)
}
