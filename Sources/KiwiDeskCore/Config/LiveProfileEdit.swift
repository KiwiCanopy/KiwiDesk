import Foundation

/// What a write of the live profile from outside Settings changes
/// (#1518, #1790): the one value the door carries to the
/// file and to an open draft alike, so the two cannot apply
/// different edits.
public enum LiveProfileEdit {
    /// A leaf of the settings — the tour's look, a bar row.
    case settings(SettingsEdit)
    /// A temporary Space added to the profile (#1790).
    case addSpace(SpaceID, AddedSpace)
    /// A Space removed from the profile (#1790).
    case removeSpace(SpaceID)
    /// A Space renamed, or placed after another (nil: first), by a
    /// verb (#4362).
    case renameSpace(SpaceID, to: SpaceID)
    case moveSpace(SpaceID, after: SpaceID?)
    /// A lineup renamed, or moved to a place, counted from 0, among
    /// those of its screen count, by a verb (#4362).
    case renameLineup(String, to: String)
    case moveLineup(String, to: Int)
    /// A lineup added with the Spaces it lacks: a temporary one kept
    /// in the profile (#4234), or Add Lineup's in the draft (#4152).
    case addLineup(Lineup, spaces: [SpaceAddition])
    /// What `keep_settings` writes (#1685): live leaves and the
    /// layouts of Spaces the profile already declares.
    case kept(KeptLeaves)
    /// The tour's replay of a preset over a changed desk (#3294):
    /// the Spaces, their layouts, the fallback and
    /// the live screens' pins, and nothing else.
    case replaceSpaces(SpaceSet)
    /// A picture for a look already worn (#4115), nil taking it off,
    /// only where that look is worn: with `recoloured`, in any colours.
    case lookWallpaper(LookWallpaper?, on: ShelfLook, recoloured: Bool)

    /// Whether landing the shared look may repaint the live look:
    /// a keep's values are live already, beside pending ones the
    /// files do not hold, so it may not (#1685), and a picture's
    /// look may be worn in colours not kept yet (#4115).
    var repaintsLiveLook: Bool {
        switch self {
        case .kept, .lookWallpaper: return false
        case .settings, .addSpace, .removeSpace, .addLineup,
            .replaceSpaces, .renameSpace:
            return true
        case .moveSpace, .renameLineup, .moveLineup: return false
        }
    }

    /// Whether the edit moves which Spaces the profile declares,
    /// so the adoption record must follow the file (#1245).
    var redeclares: Bool {
        switch self {
        case .addSpace, .removeSpace, .addLineup, .replaceSpaces,
            .renameSpace, .moveSpace:
            return true
        case .settings, .kept, .lookWallpaper, .renameLineup, .moveLineup:
            return false
        }
    }

    /// One Space `addLineup` brings along.
    public struct SpaceAddition: Sendable, Equatable {
        public let id: SpaceID
        public let space: AddedSpace

        public init(_ id: SpaceID, _ space: AddedSpace) {
            self.id = id
            self.space = space
        }
    }
}

/// The live values a keep writes (#1685): settings leaves by path
/// inside `settings` — nil removes the leaf, so the decoder's
/// default answers — and each kept Space's layout.
public struct KeptLeaves: Equatable {
    public var settings: [[String]: JSONValue?]
    public var spaceModes: [SpaceID: LayoutMode]

    public init(
        settings: [[String]: JSONValue?] = [:],
        spaceModes: [SpaceID: LayoutMode] = [:]
    ) {
        self.settings = settings
        self.spaceModes = spaceModes
    }

    /// Whether the edit writes nothing.
    var isEmpty: Bool { settings.isEmpty && spaceModes.isEmpty }

    /// `settings` with the kept leaves laid over; unchanged where
    /// the decoder refuses the result.
    func applied(to settings: TilingSettings) -> TilingSettings {
        self.settings.isEmpty
            ? settings : settings.patched(self.settings) ?? settings
    }
}

/// Where an added Space goes and what it carries: its place in
/// the list, mode, pin and icon — the fields a Settings row
/// shows (#1790).
public struct AddedSpace: Sendable, Equatable {
    /// The profile Space it follows in live order; nil puts it
    /// first.
    public let after: SpaceID?
    public let mode: LayoutMode
    /// The screen number it is pinned to, if any (#3647).
    public let pin: ScreenSlotKey?
    public let icon: String?

    public init(
        after: SpaceID?,
        mode: LayoutMode,
        pin: ScreenSlotKey?,
        icon: String?
    ) {
        self.after = after
        self.mode = mode
        self.pin = pin
        self.icon = icon
    }
}

extension Profile {
    /// Applies `edit` to this profile's file shape; a pin lands
    /// only where a set covers `monitors`, whose order numbered it.
    public mutating func apply(
        _ edit: LiveProfileEdit,
        monitors: [String]
    ) {
        switch edit {
        case .settings(let change):
            change(&settings)
        case .addSpace(let id, let added):
            spaces = orderedSpaces.inserting(id, after: added.after)
            spaceModes[id] = added.mode
            settings.spaceIcons[id] = added.icon
            if let pin = added.pin, set(matching: monitors) != nil {
                self.pin(id, to: pin)
            }
        case .removeSpace(let id):
            spaces.removeAll { $0 == id }
            spaceModes[id] = nil
            if fallbackSpace == id { fallbackSpace = nil }
            unpinAll(id)
            lineups?.removeSpace(id)
            settings.removeSpace(id)
        case .renameSpace(let old, let new):
            renameSpace(old, to: new)
        case .moveSpace(let id, let after):
            spaces = orderedSpaces.moving(id, after: after)
        case .renameLineup(let old, let new):
            lineups = lineups?.renaming(old, to: new)
        case .moveLineup(let name, let place):
            lineups = lineups?.moving(name, to: place)
        case .addLineup(let lineup, let additions):
            for added in additions {
                apply(.addSpace(added.id, added.space), monitors: monitors)
            }
            lineups = (lineups ?? []).adding(lineup)
        case .kept(let leaves):
            settings = leaves.applied(to: settings)
            spaceModes.merge(leaves.spaceModes) { $1 }
        case .replaceSpaces(let set):
            replaceSpaces(
                with: set,
                order: monitorSets.order(matching: monitors)
                    ?? ScreenOrder(monitors)
            )
        case .lookWallpaper(let picture, let look, let recoloured):
            settings.wear(picture, on: look, recoloured: recoloured)
        }
    }
}

extension GuiConfig {
    /// Applies `edit` to a Settings draft the same way it applied
    /// to the file.
    public mutating func apply(_ edit: LiveProfileEdit) {
        switch edit {
        case .settings(let change):
            change(&settings)
        case .addSpace(let id, let added):
            spaces = spaces.inserting(id, after: added.after)
            spaceModes[id] = added.mode == .bsp ? nil : added.mode
            spacePins[id] = added.pin
            settings.spaceIcons[id] = added.icon
        case .removeSpace(let id):
            removeSpace(id)
        case .renameSpace(let old, let new):
            renameSpace(from: old, to: new)
        case .moveSpace(let id, let after):
            spaces = spaces.moving(id, after: after)
        case .renameLineup(let old, let new):
            renameLineup(from: old, to: new)
        case .moveLineup(let name, let place):
            lineups = lineups.moving(name, to: place)
        case .addLineup(let lineup, let additions):
            for added in additions {
                apply(.addSpace(added.id, added.space))
            }
            lineups = lineups.adding(lineup)
        case .kept(let leaves):
            settings = leaves.applied(to: settings)
            for (id, mode) in leaves.spaceModes {
                spaceModes[id] = mode == .bsp ? nil : mode
            }
        case .replaceSpaces(let set):
            spaces = set.spaces
            spaceModes = set.spaceModes.filter { $0.value != .bsp }
            spacePins = set.pins.view(count: set.count)
            fallbackSpace = set.fallbackSpace
            lineups = set.lineups(replacing: lineups)
        case .lookWallpaper(let picture, let look, let recoloured):
            settings.wear(picture, on: look, recoloured: recoloured)
        }
    }
}
