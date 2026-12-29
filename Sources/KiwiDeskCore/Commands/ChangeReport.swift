import Foundation

/// What a socket request changed in the live settings, when it
/// asks (`report_changes`, #1685): the leaves it touched and those
/// it was asked to judge (`keep_watch`), each with where it would
/// be kept, its live value and whether that is stored. Core names;
/// the caller narrates (#96).
public struct ChangeReport: Codable, Sendable, Equatable {
    /// The saved profile that is live, if any.
    public var profile: String?
    /// The leaves the request changed, in id order.
    public var touched: [TouchedLeaf]
    /// The leaves the request asked about (`keep_watch`), judged
    /// after it ran, in id order.
    public var watched: [TouchedLeaf]

    public init(
        profile: String?,
        touched: [TouchedLeaf] = [],
        watched: [TouchedLeaf] = []
    ) {
        self.profile = profile
        self.touched = touched
        self.watched = watched
    }
}

/// One changed leaf: a JSON Pointer into the keep document
/// (`/settings/…`, `/space_modes/<id>`, `/app_wide/<field>`,
/// `/arrangement/…`), the place a keep would write it, and why it
/// cannot be kept, if so.
public struct TouchedLeaf: Codable, Sendable, Equatable {
    public var id: String
    public var owner: KeepOwner
    /// Nil when `keep_settings` can write the leaf.
    public var notKeepable: NotKeepable?
    /// Whether the live value is the one its owner stores — kept,
    /// by a keep, a Save or a value set back. False for a leaf no
    /// keep can write.
    public var stored: Bool
    /// The live value when judged; nil where the leaf is absent.
    public var value: JSONValue?
    /// Why the value does not take effect as named, on some screen
    /// in some layout (#3066); nil where it does, or where no note
    /// covers the leaf.
    public var effect: SettingEffect?

    public init(
        id: String,
        owner: KeepOwner,
        notKeepable: NotKeepable?,
        stored: Bool = false,
        value: JSONValue? = nil,
        effect: SettingEffect? = nil
    ) {
        self.id = id
        self.owner = owner
        self.notKeepable = notKeepable
        self.stored = stored
        self.value = value
        self.effect = effect
    }

    /// This leaf as the wire carries it.
    public var json: JSONValue {
        JSONValue(encoding: self) ?? .object(["id": .string(id)])
    }

    enum CodingKeys: String, CodingKey {
        case id, owner, stored, value, effect
        case notKeepable = "not_keepable"
    }
}

/// Where a kept leaf lands.
public enum KeepOwner: String, Codable, Sendable, CaseIterable {
    /// The live profile's file.
    case profile
    /// `gui.json`'s shared look, worn by every following profile.
    case sharedLook = "shared_look"
    /// `gui.json`'s shared value or app rule, which every profile
    /// without its own follows (#1685 ▸ Ruling 6c, #4461).
    case sharedRules = "shared_rules"
    /// `gui.json`'s app-wide settings, which no profile carries
    /// (#4461).
    case appWide = "app_wide"
    /// `init.lua`, which no keep writes.
    case initLua = "init_lua"
    /// Nowhere a keep can reach.
    case none
}

/// Why a leaf cannot be kept.
public enum NotKeepable: String, Codable, Sendable, CaseIterable {
    /// `init.lua` owns the config; its next reload restores Lua's
    /// value.
    case luaOwned = "lua_owned"
    /// No saved profile is live (a built-in layout).
    case noProfile = "no_profile"
    /// The lens list while a lens has a fade of its own, which only
    /// `init.lua` stores (#3246).
    case lensFade = "lens_fade"
    /// A Space the live profile does not declare.
    case temporarySpace = "temporary_space"
    /// A Screen pin or a screen number, which `save_profile` alone
    /// stores, with everything else live (#4480).
    case savedWithProfile = "saved_with_profile"
    /// The write did not land: the profile's file, or `gui.json`
    /// for the shared look, was not written.
    case notWritten = "not_written"
    /// An app-wide value while none is stored yet, which the next
    /// profile load does (#1741).
    case notAdopted = "not_adopted"
    /// The write did not land because a newer KiwiDesk wrote the
    /// file it goes to, which this build leaves read-only (#2490).
    case newerFormat = "newer_format"
    /// The leaf cannot be laid over the stored profile — alone, or
    /// with the leaves kept beside it — so nothing was written.
    case conflicting
    /// Not a leaf of the keep document.
    case unknown

    /// Whether a later state can make the leaf keepable — the
    /// Space added to the profile, the profile saved, the file
    /// writable again, the leaf kept alone — so a caller holding it
    /// asks again.
    public var isLiftable: Bool {
        switch self {
        case .temporarySpace, .notWritten, .notAdopted, .newerFormat,
            .conflicting, .lensFade, .savedWithProfile:
            return true
        case .luaOwned, .noProfile, .unknown: return false
        }
    }
}

extension CommandRequest {
    /// A request that asks for a `ChangeReport` with its answer,
    /// judging `watch` — the leaf ids a caller holds — as well.
    public static func reporting(
        _ command: String,
        args: [JSONValue]? = nil,
        watch: [String] = []
    ) -> CommandRequest {
        var request = CommandRequest(command: command, args: args)
        request.reportChanges = true
        request.keepWatch = watch.isEmpty ? nil : watch
        return request
    }
}
