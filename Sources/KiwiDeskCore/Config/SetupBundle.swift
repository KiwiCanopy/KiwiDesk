import Foundation

/// Everything a KiwiDesk backup carries as one JSON document
/// (#606): `gui.json`, profiles, and the saved palette library.
/// The contents are an ALLOW-LIST, never a directory sweep —
/// `init.lua` travels only when the export asks (#2517: code a
/// restore must not run unasked), the arrangement snapshots (this
/// Mac's session) and the socket/lock (runtime) never. Add an
/// entry only for a path something actually creates.
public struct SetupBundle: Codable, Sendable, Equatable {
    public let format: Int

    /// Top-level key `ConfigMigration.targetFormat` routes a bundle on
    /// (`ConfigMigrationTests.shapeMarkersMatchEncodedShapes`).
    static let shapeMarker = "writtenBy"

    /// Informational version string of the writing KiwiDesk build.
    public let writtenBy: String
    /// GUI-managed settings, or nil. Nil has TWO causes and only
    /// one is benign — no sidecar at all, or one that would not
    /// decode — so `exportSetup` checks `guiConfigStore.exists`
    /// rather than trusting the nil: a
    /// backup is the artifact a user makes because they are about
    /// to need it.
    public let config: GuiConfig?
    public let profiles: [Profile]
    public let palettes: [ColorPalette]
    /// The saved look library, or nil for a bundle written before
    /// looks travelled — ABSENT, which a restore leaves alone,
    /// where `[]` replaces the library with none.
    public let looks: [ShelfLook]?
    /// The Desktop bindings (#2324 ruling 10), the bundle's own
    /// field since they left `config`; nil where the source had no
    /// GUI-managed config. Keyed by the source Mac's Desktop stamps,
    /// so on another Mac they stay dormant until that Desktop
    /// exists — never resolved through the Mission Control number.
    public let profileBindings: [DesktopKey: DesktopBinding]?
    /// The source's `init.lua`, carried only when the export asked
    /// (#2517); a restore replaces this Mac's only when asked too.
    public let initLua: String?
    /// The look library's pictures by name (#3478), or nil for a
    /// bundle written before they travelled, which a restore leaves
    /// alone.
    public let wallpapers: [String: Data]?

    public init(
        format: Int = SetupBundle.currentFormat,
        writtenBy: String,
        config: GuiConfig?,
        profiles: [Profile],
        palettes: [ColorPalette],
        looks: [ShelfLook]? = nil,
        profileBindings: [DesktopKey: DesktopBinding]? = nil,
        initLua: String? = nil,
        wallpapers: [String: Data]? = nil
    ) {
        self.format = format
        self.writtenBy = writtenBy
        self.config = config
        self.profiles = profiles
        self.palettes = palettes
        self.looks = looks
        self.profileBindings = profileBindings
        self.initLua = initLua
        self.wallpapers = wallpapers
    }

    /// Whether this build can read the bundle format.
    public var isReadable: Bool {
        format <= SetupBundle.currentFormat
    }

    /// Whether this bundle replaces `artifact` — and the
    /// distinction is ABSENT, not empty: the export always writes
    /// both arrays, so `[]` means the source Mac had none, and
    /// replacing with none is what "a restore replaces; it never
    /// merges" promises. Only `config == nil` is a true absence.
    public func replaces(_ artifact: ConfigArtifact) -> Bool {
        switch artifact {
        case .guiConfig: return config != nil
        case .profiles, .palettes: return true
        case .looks: return looks != nil
        case .wallpapers: return wallpapers != nil
        case .desktopBindings: return profileBindings != nil
        case .migrationBackups, .machineConfig, .syncStamp, .syncLedger,
            .clipboard:
            return false
        }
    }

    /// Whether it carries settings, profiles, palettes or looks —
    /// what a restore leaving `init.lua` alone writes.
    public var carriesSetup: Bool {
        config != nil || !profiles.isEmpty || !palettes.isEmpty
            || !(looks ?? []).isEmpty || !(wallpapers ?? [:]).isEmpty
    }

    /// True when bundle carries nothing a restore could write.
    public var isEmpty: Bool { !carriesSetup && initLua == nil }
}

/// Structural outcome of a backup restore (#96).
public struct RestoreOutcome: Equatable, Sendable {
    /// Profiles that could not be written.
    public let skippedProfiles: [String]
    /// Palettes dropped for shadowing built-ins or duplicate names.
    public let refusedPalettes: Int
    /// Looks dropped the same way (#1684).
    public var refusedLooks = 0
    /// Look pictures no library would take, which a look then draws
    /// without; logged, and left out of `isClean`.
    var refusedPictures = 0
    /// What the restore did with `init.lua` (#2517).
    public var initLua: InitLuaRestore = .notCarried

    public var isClean: Bool {
        skippedProfiles.isEmpty && refusedPalettes == 0
            && refusedLooks == 0
    }

    /// Whether this Mac now holds all that came in.
    var tookEverything: Bool { isClean && refusedPictures == 0 }
}

/// What an export did with `init.lua` (#2517).
public enum InitLuaExport: String, Equatable, Sendable {
    /// The export was not asked to carry it.
    case notAsked = "not_asked"
    /// Carried.
    case included
    /// Asked, and this Mac has none.
    case none
}

/// What a restore did with `init.lua` (#2517).
public enum InitLuaRestore: String, Equatable, Sendable {
    /// The backup carries none, so this Mac's stayed.
    case notCarried = "not_carried"
    /// The backup's replaced this Mac's, which went to the Trash.
    case replaced
    /// The sync folder holds none, so this Mac's went to the Trash.
    case removed
    /// The backup carries one and the restore was not asked to
    /// take it, so this Mac's stayed.
    case leftAlone = "left_alone"
}

/// Structured error cases for backup read/write operations (#96).
public enum SetupBundleError: Error, Equatable, Sendable {
    /// The file could not be read or is not JSON.
    case unreadable
    /// Valid JSON that is not a KiwiDesk backup.
    case notABackup
    /// Written by a newer KiwiDesk format.
    case newerFormat(found: Int, supported: Int)
    /// A backup that contains no restoreable items.
    case empty
    /// Writing failed, naming the target file.
    case couldNotWrite(name: String)
    /// Existing `gui.json` failed to decode during export.
    case unreadableSettings
    /// Existing `gui.json` was written by a newer KiwiDesk, so an
    /// export would leave it out.
    case newerSettings(found: Int, supported: Int)
    /// Existing `palettes.json` failed to decode during export (#945).
    case unreadablePalettes
    /// Existing `looks.json` failed to decode during export (#1684).
    case unreadableLooks
    /// An export asked for `init.lua` and it could not be read
    /// (#2517).
    case unreadableInitLua
    /// Target Mac is Lua-owned, so the settings half could not
    /// apply: `loadConfig` never reads the restored rules and
    /// keybindings there while the profile-scoped half applies
    /// anyway — a half-landed restore, and reporting success for
    /// it is the failure this case exists to prevent.
    case luaOwnsThisMac
}
