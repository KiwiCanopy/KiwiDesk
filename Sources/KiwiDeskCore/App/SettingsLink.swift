import Foundation

/// What a verb tells an open Settings window, and asks of it, that no
/// other hook carries (#4360, #4362). The app wires it once
/// (`wireDashboardAdopters`).
public struct SettingsLink {
    /// A verb changed which profiles there are, or a profile's name
    /// or screen setups.
    public var onProfilesChanged: ProfilesChanged = { _ in }
    /// Whether Settings holds unsaved edits, to any edit target. The
    /// ask commits the text being typed first, as a quit's does. A
    /// verb that renames refuses then: the draft tracks its own
    /// renames and cannot take one from outside.
    public var isDraftDirty: @MainActor () -> Bool = { false }

    /// A verb changed the saved palettes (#4361).
    public var onPalettesChanged: @MainActor () -> Void = {}

    /// A verb changed whether KiwiDesk opens at login (#4366).
    public var onAutoStartChanged: @MainActor () -> Void = {}

    /// A verb chose the sync folder or switched following (#4370).
    public var onSyncChoiceChanged: @MainActor () -> Void = {}

    /// Sorts recovered shortcuts into actions by the GUI's catalog
    /// (#4372); nil where no GUI runs, and `adopt_config` refuses.
    public var classifyShortcuts: (@MainActor (inout GuiConfig) -> Void)?
    /// `adopt_config` put `init.lua` under Settings' management and
    /// left these shortcuts out.
    public var onConfigAdopted:
        @MainActor ([NavigationChords.Dropped]) -> Void = { _ in }

    public init() {}
}
