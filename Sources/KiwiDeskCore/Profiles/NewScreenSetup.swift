import Foundation

/// A screen change put the connected screens on a setup no profile
/// holds, and the user owes the choice of profile and numbers
/// (#3648). Structure only: the GUI narrates it.
public struct NewScreenSetup: Sendable, Equatable {
    public let screenCount: Int
    /// The profile applied for now: the one last used with this
    /// many screens, else the one running (#3644), or the bound
    /// profile; nil for the Standard.
    public let suggested: String?
    /// The Desktop whose binding loaded `suggested`, nil for the
    /// ordinary ask. A bound ask offers only Use and Later (#3648 ▸
    /// Sitting A ruling 2).
    public let boundDesktop: Int?
    /// The screens asked about; an answer for others is stale.
    public let fingerprints: [String]

    public init(
        screenCount: Int,
        suggested: String?,
        boundDesktop: Int? = nil,
        fingerprints: [String]
    ) {
        self.screenCount = screenCount
        self.suggested = suggested
        self.boundDesktop = boundDesktop
        self.fingerprints = fingerprints
    }
}

/// Every screen report's answer (`KiwiCore.onNewScreenSetup`): the
/// ask the connected screens owe, nil where none is owed, and
/// whether the report announces it — the first report or a settled
/// count change. An unannounced ask opens no window; it only tells
/// an open one which screens are connected now.
public typealias NewScreenSetupAsked =
    @MainActor (_ ask: NewScreenSetup?, _ announcing: Bool) -> Void

/// Why a New Screen Setup answer was refused. Structure only: the
/// GUI narrates it.
public enum NewScreenSetupRefusal: Error, Equatable, Sendable {
    /// The connected screens are no longer the ones asked about.
    case screensChanged
    /// No built-in Standard plans for this many screens.
    case noStandard
    /// An arrangement names a screen past the connected ones, another
    /// count's number, or a Space the profile does not list.
    case arrangementInvalid
    /// The profile stores an arrangement for this many screens, so
    /// Use and Later renumber its screens and move no Space.
    case arrangementStored
}

/// One connected screen as the window draws it for a profile: the
/// number that profile's order gives it, whether the profile already
/// knew the screen at that number, the Spaces the number brings,
/// and the temporary Space the heal minted for a screen it leaves
/// empty (#3802).
public struct NewScreenSetupScreen: Sendable, Equatable, Identifiable {
    public let display: Display
    public let number: Int
    /// The profile stores this screen at this number.
    public let keeps: Bool
    public let spaces: [SpaceID]
    /// The heal's seed on this screen where `spaces` is empty: Use,
    /// Copy… and New Profile… add it to the profile they store.
    public let seed: SpaceID?

    public var id: DisplayID { display.id }

    public init(
        display: Display,
        number: Int,
        keeps: Bool,
        spaces: [SpaceID],
        seed: SpaceID? = nil
    ) {
        self.display = display
        self.number = number
        self.keeps = keeps
        self.spaces = spaces
        self.seed = seed
    }
}
