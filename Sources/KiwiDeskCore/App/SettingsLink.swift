import Foundation

/// What a verb tells an open Settings window, and asks of it, that no
/// other hook carries (#4360, #4362). The app wires it once
/// (`wireDashboardAdopters`).
public struct SettingsLink {
    /// A verb changed which profiles there are, or a profile's name
    /// or screen setups.
    public var onProfilesChanged: ProfilesChanged = { _ in }
    /// Whether Settings holds unsaved edits, to any edit target. A
    /// verb that renames refuses then: the draft tracks its own
    /// renames and cannot take one from outside.
    public var isDraftDirty: @MainActor () -> Bool = { false }

    /// A verb changed whether KiwiDesk opens at login (#4366).
    public var onAutoStartChanged: @MainActor () -> Void = {}

    /// A verb chose the sync folder or switched following (#4370).
    public var onSyncChoiceChanged: @MainActor () -> Void = {}

    public init() {}
}
