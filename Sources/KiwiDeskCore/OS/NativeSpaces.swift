import CoreGraphics
import Foundation

/// A native macOS Space (Mission Control desktop).
/// Detection of native macOS Spaces via SkyLight.
///
/// All queries return nil/empty when the private APIs are
/// unavailable; callers must treat that as "single space" and
/// rely on the Accessibility fallback.
public enum NativeSpaces {
    /// The currently active space, or nil without SkyLight.
    public static func activeSpaceID() -> SkyLight.SpaceID? {
        #if DEBUG
            if let override = activeSpaceIDOverride {
                return override
            }
        #endif
        guard let cid = SkyLight.connection,
            let getActiveSpace = SkyLight.getActiveSpace
        else { return nil }
        let space = getActiveSpace(cid)
        return space != 0 ? space : nil
    }

    /// Current space of display by UUID
    /// (`SLSManagedDisplayGetCurrentSpace`, #1023, 2026-08-26).
    public static func currentSpace(
        displayUUID: String
    ) -> SkyLight.SpaceID? {
        #if DEBUG
            if let override = currentSpaceOverride {
                return override(displayUUID)
            }
        #endif
        guard let cid = SkyLight.connection,
            let currentSpace = SkyLight.displayCurrentSpace
        else { return nil }
        let space = currentSpace(cid, displayUUID as CFString)
        return space != 0 ? space : nil
    }

    /// All spaces across all displays.
    public static func allSpaces() -> [NativeSpace] {
        #if DEBUG
            if let override = spacesOverride {
                return override
            }
        #endif
        guard let cid = SkyLight.connection,
            let copySpaces = SkyLight.copyManagedDisplaySpaces,
            let unmanaged = copySpaces(cid)
        else { return [] }
        let array = unmanaged.takeRetainedValue()
        guard let displays = array as? [[String: Any]] else {
            return []
        }
        return parse(displays)
    }

    /// The plist walk, split out so a test feeds a dictionary
    /// rather than the host's WindowServer (#1147). Position in
    /// the array is the Mission Control order; the ids are not
    /// sorted and never were.
    public static func parse(
        _ displays: [[String: Any]]
    ) -> [NativeSpace] {
        var result: [NativeSpace] = []
        for display in displays {
            let uuid =
                display["Display Identifier"] as? String ?? ""
            let current =
                (display["Current Space"] as? [String: Any])?[
                    "id64"
                ] as? UInt64
            let spaces =
                display["Spaces"] as? [[String: Any]] ?? []
            for space in spaces {
                guard let id = space["id64"] as? UInt64 else {
                    continue
                }
                let type = space["type"] as? Int ?? 0
                result.append(
                    NativeSpace(
                        id: id,
                        displayUUID: uuid,
                        isCurrent: id == current,
                        isUser: type == 0,
                        identity: identity(in: space),
                        fullScreenWindows: type == 0
                            ? [] : fullScreenWindows(in: space)
                    )
                )
            }
        }
        return result
    }

    /// The windows a full-screen Space shows as its tiles (two in
    /// Split View), else its one `fs_wid` (#2949). The Space also
    /// hosts the app's toolbar and title-bar windows, which these
    /// keys never name. Keys observed on macOS 27.2 (2026-11-07);
    /// a missing key seeds nothing.
    private static func fullScreenWindows(
        in space: [String: Any]
    ) -> [WindowID] {
        let layout = space["TileLayoutManager"] as? [String: Any]
        let tiles = layout?["TileSpaces"] as? [[String: Any]] ?? []
        let ids = tiles.compactMap {
            ($0["TileWindowID"] as? NSNumber)?.uint32Value
        }
        if !ids.isEmpty { return ids.map(WindowID.init) }
        guard let fs = (space["fs_wid"] as? NSNumber)?.uint32Value
        else { return [] }
        return [WindowID(fs)]
    }

    /// KiwiDesk's stamp on one space dictionary. Only the key
    /// `DesktopIdentity.plistKey` names — every other
    /// `kiwidesk.` entry belongs to something else and is not
    /// this read's business.
    private static func identity(
        in space: [String: Any]
    ) -> DesktopIdentity? {
        guard
            let raw = space[DesktopIdentity.plistKey] as? String,
            !raw.isEmpty
        else { return nil }
        return DesktopIdentity(raw: raw)
    }

    /// 1-based Mission Control number of space.
    public static func number(
        of id: SkyLight.SpaceID,
        in spaces: [NativeSpace]
    ) -> Int? {
        spaces
            .filter(\.isUser)
            .firstIndex { $0.id == id }
            .map { $0 + 1 }
    }

    /// 1-based place of `id` among its own screen's user
    /// Desktops — the switch plate's filled dot, never a label:
    /// Mission Control numbers every Desktop with
    /// `number(of:in:)`, across screens (#3103).
    public static func screenPlace(
        of id: SkyLight.SpaceID,
        in spaces: [NativeSpace]
    ) -> Int? {
        guard let host = spaces.first(where: { $0.id == id }) else {
            return nil
        }
        return
            spaces
            .filter { $0.isUser && $0.displayUUID == host.displayUUID }
            .firstIndex { $0.id == id }
            .map { $0 + 1 }
    }

    /// The durable key `id` files under (#1147) — the array
    /// form of `DesktopSnapshot.key(of:)`, for a caller holding
    /// the topology rather than a snapshot. Both spell the
    /// verdict once, here.
    public static func key(
        of id: SkyLight.SpaceID,
        in spaces: [NativeSpace]
    ) -> DesktopKey? {
        guard let native = spaces.first(where: { $0.id == id }),
            native.isUser
        else { return nil }
        if let identity = native.identity {
            return .identity(identity)
        }
        return number(of: id, in: spaces).map(DesktopKey.number)
    }

    /// Whether space is a regular user desktop (#670).
    public static func isUserSpace(
        _ id: SkyLight.SpaceID,
        in spaces: [NativeSpace]
    ) -> Bool {
        spaces.first { $0.id == id }?.isUser ?? true
    }

    /// Whether active native space is a user desktop (`isUser`, #670).
    public static func activeSpaceIsUser() -> Bool {
        #if DEBUG
            if let override = activeSpaceIsUserOverride {
                return override
            }
        #endif
        guard let id = activeSpaceID() else { return true }
        return isUserSpace(id, in: allSpaces())
    }

    /// Whether space on display is a user desktop; a screen no
    /// Desktop reading filed is answered by `live` (#2937). `uuid`
    /// is the display's, read through the caller's seam (#3442);
    /// `display` keys only the DEBUG override.
    public static func currentSpaceIsUser(
        display: DisplayID,
        uuid: String?,
        filed: [String: Bool],
        live: (String) -> Bool
    ) -> Bool {
        #if DEBUG
            if let override = currentSpaceIsUserOverride {
                return override(display)
            }
        #endif
        return spaceIsUser(
            on: uuid,
            filed: filed,
            live: live
        )
    }

    /// A screen's filed verdict where the last Desktop reading
    /// named it, else the `live` read; true for an unknown screen,
    /// as `currentSpaceIsUser(on:)` answers (#2667).
    static func spaceIsUser(
        on uuid: String?,
        filed: [String: Bool],
        live: (String) -> Bool
    ) -> Bool {
        guard let uuid else { return true }
        return shownEntry(filed, screen: uuid) ?? live(uuid)
    }

    /// The entry a Desktop reading filed for the screen `uuid`
    /// names. Shared Spaces key the one managed display by a
    /// synthetic id that names no screen, so a lone entry keyed by
    /// no screen UUID answers; a lone screen's entry never answers
    /// for another screen.
    static func shownEntry<T>(_ map: [String: T], screen uuid: String) -> T? {
        if let entry = map[uuid] { return entry }
        guard map.count == 1, let lone = map.first,
            UUID(uuidString: lone.key) == nil
        else { return nil }
        return lone.value
    }

    #if DEBUG
        /// Pins the Desktop number for BOTH readers — outside a
        /// topology fixture they are the same number, and pinning
        /// one but not the other reads the host's WindowServer
        /// through the unpinned one (#523). A test needing them
        /// to DIVERGE pins the topology instead: `spacesOverride`,
        /// `mainDisplayUUIDOverride` AND `activeSpaceIDOverride`
        /// (review 2026-08-18).
        public static nonisolated(unsafe) var activeDesktopNumberOverride: Int?
        public static nonisolated(unsafe) var activeSpaceIsUserOverride: Bool?
        /// Override for per-display pointer verification (#1023).
        public static nonisolated(unsafe) var currentSpaceOverride:
            ((String) -> SkyLight.SpaceID?)?
        /// The whole verdict per fixture display, filed and live.
        /// Process-wide, so it leaks between suites: a new test pins
        /// `desktopMemory.userSpaceVerdict` instead (#4055, #4056).
        public static nonisolated(unsafe) var currentSpaceIsUserOverride:
            ((DisplayID) -> Bool)?
        public static nonisolated(unsafe) var spacesOverride: [NativeSpace]?
        public static nonisolated(unsafe) var activeSpaceIDOverride:
            SkyLight.SpaceID?
        public static nonisolated(unsafe) var mainDisplayUUIDOverride: String?
        public static nonisolated(unsafe) var displayUUIDOverride:
            ((DisplayID) -> String?)?
    #endif

    /// The native Space the WindowServer hosts `window` on — the
    /// compositor's answer, independent of any notification's
    /// timing (#1207). Nil without SkyLight. Production reads it
    /// through `DesktopMemory.readWindowSpace` alone (#1146,
    /// `DesktopCensusSeamTests`), which a test pins per core.
    public static func nativeSpace(
        of window: WindowID
    ) -> SkyLight.SpaceID? {
        guard let connection = SkyLight.connection else { return nil }
        return SkyLight.windowSpace(
            window.raw,
            connection: connection
        )
    }

    /// Mission Control number of active space (#888).
    public static func activeSpaceNumber() -> Int? {
        #if DEBUG
            if let override = activeDesktopNumberOverride {
                return override
            }
        #endif
        guard let id = activeSpaceID() else { return nil }
        return number(of: id, in: allSpaces())
    }

    /// C signature of CGDisplayCreateUUIDFromDisplayID, which
    /// current SDKs no longer expose to Swift directly.
    private typealias DisplayUUIDFn =
        @convention(c) (UInt32) -> Unmanaged<CFUUID>?

    private static let createDisplayUUIDSymbol = globalSymbol(
        "CGDisplayCreateUUIDFromDisplayID",
        as: DisplayUUIDFn.self
    )

    /// CoreGraphics is already loaded; look the symbol up in the
    /// global namespace.
    static func globalSymbol<T>(
        _ name: String,
        as type: T.Type
    ) -> PrivateSymbol<T> {
        guard let sym = dlsym(dlopen(nil, RTLD_LAZY), name) else {
            return PrivateSymbol(name: name, function: nil)
        }
        return PrivateSymbol(
            name: name,
            function: unsafeBitCast(sym, to: type)
        )
    }

    private static var createDisplayUUID: DisplayUUIDFn? {
        createDisplayUUIDSymbol.function
    }

    /// The display-UUID lookup for `self_test` (#1889) — its name
    /// and whether it resolved, never the function.
    static var displayUUIDResolution: SymbolResolution {
        createDisplayUUIDSymbol.resolution
    }

    /// Stable UUID string for a display, used by SkyLight APIs.
    public static func displayUUID(
        for display: DisplayID
    ) -> String? {
        #if DEBUG
            if let override = displayUUIDOverride {
                return override(display)
            }
        #endif
        guard let createDisplayUUID,
            let uuid = createDisplayUUID(display.raw)?
                .takeRetainedValue()
        else { return nil }
        let string = CFUUIDCreateString(nil, uuid)
        return string as String?
    }
}
