import Foundation

/// Why `new_lineup` makes none (#4234). Core names it; the bar's row
/// words it, and `description` is the command's English.
public enum NewLineupRefusal: Equatable, CustomStringConvertible {
    /// A call in `init.lua`, which would make one at every load.
    case configLoading
    /// With no profile or Standard live no Space is temporary, so
    /// nothing would clean the new ones up.
    case noArrangement
    /// One area shows one Space.
    case oneArea
    /// Several screens no area tells apart.
    case sameScreens

    /// Why `screens` screens holding `areas` areas can show no lineup,
    /// nil where they can: the live engine and Settings' draft ask it.
    public static func over(areas: Int, screens: Int) -> Self? {
        if areas >= 2 { return nil }
        return screens < 2 ? .oneArea : .sameScreens
    }

    public var description: String {
        switch self {
        case .configLoading:
            return "new_lineup runs from a shortcut or an event, "
                + "never while the config loads"
        case .noArrangement:
            return "no profile is live; save this setup as a profile first"
        case .oneArea:
            return "A lineup needs at least two areas: connect another "
                + "screen or split this one"
        case .sameScreens:
            return "Identical screens cannot be told apart, so a lineup "
                + "finds only one area here"
        }
    }
}
