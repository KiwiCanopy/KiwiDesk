import Foundation

/// Everything a KiwiDesk backup carries as one JSON document
/// (#606): `gui.json`, profiles, and the saved palette library.
/// The contents are an ALLOW-LIST, never a directory sweep —
/// `init.lua` travels only when the export asks (#2517: code a
/// restore must not run unasked), the arrangement snapshots (this
/// Mac's session) and the socket/lock (runtime) never. Add an
/// entry only for a path something actually creates.
public struct SetupBundle: Codable, Sendable, Equatable {
    /// Supported bundle format version. Not a compatibility shim —
    /// a refusal signal: this is the one artifact that legitimately
    /// outlives the build, and `JSONDecoder` is lenient, so a
    /// future-format bundle would decode "successfully" with data
    /// silently dropped. One integer turns that into a refusal.
    /// 2 = the bar-content rename (owner ruling 2026-08-19);
    /// 3 = the scroll-duration rename, on `[Profile]` alone
    /// (#1020 — `GuiConfig.currentFormat` carries why its half
    /// deliberately did not move);
    /// 4 = the Desktop-binding objects (#1147), which reach a
    /// bundle because it carries `config` inline;
    /// 5 = the retired `resize.feedback` drop (#1255), on
    /// `[Profile]` alone again — the same split #1020 took, and
    /// for the same reason;
    /// 6 = the absent Liquid Glass leaves filled (#1369), on
    /// `[Profile]` alone once more;
    /// 7 = the track limit lifted to count the overflow track
    /// (#1354), on `[Profile]` alone again;
    /// 8 = a Desktop binding's per-count profile list (#1436),
    /// which reaches a bundle the way 4 did;
    /// 9 = a dormant profile, a `[Profile]` entry with no monitor
    /// set beside its `monitor_count` (#1530);
    /// 10 = a Desktop binding entry scoped to one screen setup
    /// (#1609), which reaches a bundle the way 4 and 8 did;
    /// 11 = a shortcut override's left-out combo (#1393), on
    /// `[Profile]` alone;
    /// 12 = the bars' shared fields moved to `kiwishelf` (#1517),
    /// on `[Profile]` alone;
    /// 13 = the drag markers' and sticky mark's Liquid Glass
    /// leaves filled (#1620/#1621), on `[Profile]` alone;
    /// 14 = `float_nudge` retired for `float_placement` (#1674),
    /// on `[Profile]` alone;
    /// 15 = the look library joined (#1684), so an older build
    /// refuses a bundle whose looks it would drop.
    /// 16 = each bar took its edge back from `kiwishelf` (#1731),
    /// on `[Profile]` alone.
    /// 17 = `space_bar.glyph_cap` became `glyph_span` (#1528),
    /// on `[Profile]` alone.
    /// 18 = a profile states which look it wears, one from before
    /// stamped `own` (#1752), on `[Profile]` alone.
    /// 19 = `app_bar.content` retired (#1528), on `[Profile]`
    /// alone.
    /// 20 = a layer holds one chord per navigation action (#1797),
    /// which reaches a bundle's `config` and its `[Profile]` alike.
    /// 21 = the Space switch plates' Liquid Glass leaf filled
    /// (#1956), on `[Profile]` alone; the step retired with the
    /// slide (#2228).
    /// 22 = a stored app shortcut calls `focus_or_spawn` (#1511),
    /// which reaches a bundle's `config` and its `[Profile]` alike.
    /// 23 = a layer override's left-out layer (#2022), on
    /// `[Profile]` alone.
    /// 24 = a stored `on_space_change: false` turned on once
    /// (#1931), on `[Profile]` alone; retired with the slide
    /// (#2228).
    /// 25 = #2143's `space_change` step, withdrawn unreleased by
    /// #2228; kept so a development build's bundle still loads.
    /// 26 = KiwiHub's sides open through `kiwihub.show` (#2265),
    /// which reaches a bundle's `config` and its `[Profile]` alike.
    /// 27 = the layouts side became View (#2309), in a bundle's
    /// `config` and its `[Profile]` alike.
    /// 28 = `desktop_spaces` left `config` for this Mac's
    /// `machine.json` (#2324) and never travels.
    /// 29 = a profile's stable `id` (#2324), on `[Profile]`, and
    /// the Desktop bindings as the bundle's own field.
    /// 30 = gui config 11 (#2324), the top-ups' `shortcut_offer`,
    /// reaches a bundle's `config` inline: an older build refuses
    /// the bundle as newer rather than as no backup.
    /// 31 = a bar's on/off switch became `visibility: hidden`
    /// (#761), on `[Profile]` alone.
    /// 32 = `min_window_size` per layout (#2237), on `[Profile]`
    /// alone; 31 is #761's, a parallel branch.
    /// 33 = 32's bundles cross #761's step too (Profile 26).
    /// 34 = the shortcut base (#2460), in a bundle's `config` and
    /// its `[Profile]` alike.
    /// 35 = the shelf's glide became its expand (owner ruling,
    /// 2026-10-21), in a bundle's `[Profile]`, its `config`'s
    /// shared look and its looks alike.
    /// 36 = `init.lua` carried on request (#2517): an older build
    /// would drop a carried one silently.
    /// 37 = `space.cue` became `space.transition` (#2524), in a
    /// bundle's `config`.
    /// 38 = `overflow_style` retired (#2235), in a bundle's
    /// `config` and its `[Profile]` alike.
    /// 39 = the per-layout `wrap_focus` retired for `focus_wrap`
    /// (#2493), in a bundle's `config` and its `[Profile]` alike.
    /// 40 = the seeded pin row on ⌃⌥P runs Pocket (#2446), in a
    /// bundle's `config` and its `[Profile]` alike.
    /// 41 = the pocket's edge and position moved onto KiwiShelf
    /// (#2678), in a bundle's `[Profile]`.
    /// 42 = the drag markers' look retired (#2797), in every shape a
    /// bundle carries.
    /// 43 = the app-wide pocket capacity crossed onto each
    /// profile's `kiwishelf.pocket_visibility` (#2978), from a
    /// bundle's `config` into its `[Profile]`.
    /// 44 = a binding may be a key sequence (#1871), in a bundle's
    /// `config` and its `[Profile]` alike, with no step.
    /// 45 = mouse and trackpad gestures are one `gesture` map
    /// (#3199), in a bundle's `config` and its `[Profile]` alike.
    /// 46 = a 0 reveal or expand duration is its toggle off
    /// (#3236), in every shape a bundle carries.
    /// 47 = a look carries no animation length (#3237), in every
    /// look a bundle carries.
    /// 48 = a lens's fade length and curve overrides are cleared
    /// (#3246), in a bundle's `config`.
    /// 49 = an absent slide or fade in a bundle's `config` reads
    /// 4.2's 300 ms, written explicitly (#3254).
    /// 50 = the `gesture` map may hold the four-finger pinch and
    /// spread slots (#1873), in a bundle's `config` and its
    /// `[Profile]` alike, with no step.
    /// 51 = a stored `long_swipes: false` in a bundle's `config`
    /// turns on (#1873); a profile's override keeps its own; and
    /// every `scroll_gesture` group loses the point `step_distance`.
    /// 52 = a colour set wearing a bundled palette with an Automatic
    /// handle takes that palette's handle colour (#3409), in its
    /// `config`'s shared look, its `[Profile]` and its looks.
    /// 53 = the `gesture` map is one map per layer, today's the
    /// default layer's (#3535), in a bundle's `config` and its
    /// `[Profile]` alike.
    /// 54 = a profile's Screen pins are its own, keyed by screen
    /// number (#3647), in a bundle's `[Profile]`.
    /// 55 = a bundle carries the pictures its looks set (#3478), so
    /// an older build refuses it rather than restoring the looks
    /// without them.
    /// 56 = a profile's screen splits are per-mille shares keyed by
    /// screen number (#3647), in a bundle's `[Profile]`.
    /// 57 = a profile's bar and pocket per-screen maps are keyed by
    /// screen number (#3647), in a bundle's `[Profile]`.
    /// 58 = a bundle's `[Profile]` carries no `"default"` flag
    /// (#3648); a restore seeds no Mac's default from one.
    /// 59 = a bundle's `[Profile]` names each screen number's screen
    /// count and keeps a pin per count (#3644).
    /// 60 = a bundle's `profile_bindings` entries name their screen
    /// count (#3644); no step, as `DesktopBindingsFile` 2.
    /// 61 = a bundle's `[Profile]` lists the counts the numbered
    /// plan's crossing owes (#3805).
    /// 62 = a bundle's `[Profile]` has what that crossing owed
    /// crossed in its pins and carries no debt (#3810).
    /// 63 = two bundled looks have new names and Taskbar's bar is
    /// solid (#3927), in a bundle's `config`, `[Profile]` and looks.
    /// 64 = KiwiOS 09 worn unchanged has no outline (#4080), in a
    /// bundle's `config` and `[Profile]`; its looks stay.
    /// 65 = Kiwi 11's, KiwiOS 09's and Sakura's bars and Clean Light
    /// have new colours (#4090), in a bundle's `config`, `[Profile]`
    /// and looks; its palettes stay.
    public static let currentFormat = 65

    public let format: Int

    /// Top-level key `ConfigMigration.targetFormat` routes a bundle on
    /// (`ConfigMigrationTests.shapeMarkersMatchEncodedShapes`).
    static let shapeMarker = "writtenBy"

    /// Informational version string of the writing KiwiDesk build.
    public let writtenBy: String
    /// GUI-managed settings, or nil. Nil has TWO causes and only
    /// one is benign — no sidecar at all, or one that would not
    /// decode — so `exportSetup` checks `guiConfigStore.exists`
    /// rather than trusting the nil (code-reviewer 2026-08-17): a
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
    /// merges" promises. Only `config == nil` is a true absence
    /// (architect-reviewer 2026-08-17).
    public func replaces(_ artifact: ConfigArtifact) -> Bool {
        switch artifact {
        case .guiConfig: return config != nil
        case .profiles, .palettes: return true
        case .looks: return looks != nil
        case .wallpapers: return wallpapers != nil
        case .desktopBindings: return profileBindings != nil
        case .migrationBackups, .machineConfig, .syncStamp, .syncLedger:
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

/// Structural outcome of a backup restore
/// (#96, architect-reviewer 2026-08-17).
public struct RestoreOutcome: Equatable, Sendable {
    /// Profiles that could not be written.
    public let skippedProfiles: [String]
    /// Palettes dropped for shadowing built-ins or duplicate names.
    public let refusedPalettes: Int
    /// Looks dropped the same way (#1684).
    public var refusedLooks = 0
    /// What the restore did with `init.lua` (#2517).
    public var initLua: InitLuaRestore = .notCarried

    public var isClean: Bool {
        skippedProfiles.isEmpty && refusedPalettes == 0
            && refusedLooks == 0
    }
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
