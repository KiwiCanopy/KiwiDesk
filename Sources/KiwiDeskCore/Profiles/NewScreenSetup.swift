import Foundation

/// A screen change put the connected screens on a setup no profile
/// holds, and the user owes the choice of profile and numbers
/// (#3648). Structure only: the GUI narrates it.
public struct NewScreenSetup: Sendable, Equatable {
    public let screenCount: Int
    /// The profile applied for now: the one last used with this
    /// many screens, or the bound profile; nil for the Standard.
    public let suggested: String?
    /// The Desktop whose binding loaded `suggested`, nil for the
    /// ordinary ask. A bound ask offers only Use and Later (#3648 ▸
    /// Sitting A ruling 2).
    public let boundDesktop: Int?

    public init(
        screenCount: Int,
        suggested: String?,
        boundDesktop: Int? = nil
    ) {
        self.screenCount = screenCount
        self.suggested = suggested
        self.boundDesktop = boundDesktop
    }
}

/// Fired when a screen change owes a New Screen Setup answer
/// (`KiwiCore.onNewScreenSetup`).
public typealias NewScreenSetupAsked =
    @MainActor (NewScreenSetup) -> Void

/// One connected screen as the window draws it for a profile: the
/// number that profile's order gives it, whether the profile already
/// knew the screen at that number, and the Spaces the number brings.
public struct NewScreenSetupScreen: Sendable, Equatable, Identifiable {
    public let display: Display
    public let number: Int
    /// The profile stores this screen at this number.
    public let keeps: Bool
    public let spaces: [SpaceID]

    public var id: DisplayID { display.id }

    public init(
        display: Display,
        number: Int,
        keeps: Bool,
        spaces: [SpaceID]
    ) {
        self.display = display
        self.number = number
        self.keeps = keeps
        self.spaces = spaces
    }
}
