import Foundation

/// One reading of every user Desktop's layer-0 windows (#1146),
/// shown Desktops included: which native Space hosts each window,
/// who owns it, and whether it is up or parked there — plus, for
/// the boot seed, the windows hidden full-screen Spaces show
/// (`hiddenFullScreenHosts`, #2949). Pure once built, so every
/// consumer decides from one snapshot.
public struct DesktopCensus: Sendable, Equatable {
    public struct Host: Sendable, Equatable {
        public let space: SkyLight.SpaceID
        public let pid: pid_t
        /// Listed among the Desktop's UP windows — neither
        /// minimized nor hidden with its app.
        public let isUp: Bool

        public init(space: SkyLight.SpaceID, pid: pid_t, isUp: Bool) {
            self.space = space
            self.pid = pid
            self.isUp = isUp
        }
    }

    /// The Desktop hosting each layer-0 window of another process.
    public let hosts: [WindowID: Host]
    /// The user Desktops some display currently shows.
    public let shown: Set<SkyLight.SpaceID>
    /// The topology's native full-screen Spaces, whose windows
    /// `hosts` never lists (#2930).
    public let fullScreen: Set<SkyLight.SpaceID>
    /// The layer-0 windows of another process on a full-screen
    /// Space no display shows, read for the boot seed (#2949).
    public let hiddenFullScreenHosts: [WindowID: Host]

    public init(
        hosts: [WindowID: Host],
        shown: Set<SkyLight.SpaceID>,
        fullScreen: Set<SkyLight.SpaceID> = [],
        hiddenFullScreenHosts: [WindowID: Host] = [:]
    ) {
        self.hosts = hosts
        self.shown = shown
        self.fullScreen = fullScreen
        self.hiddenFullScreenHosts = hiddenFullScreenHosts
    }

    /// Hosted on a user Desktop nobody shows.
    public func isAway(_ id: WindowID) -> Bool {
        guard let host = hosts[id] else { return false }
        return !shown.contains(host.space)
    }

    /// Builds the census from the topology and two readers —
    /// pure, so `DesktopCensusTests` needs no WindowServer. A
    /// window listed on more than one Desktop (an all-spaces
    /// overlay) keeps a SHOWN host over an unshown one, so it is
    /// never read as away. Our own windows are hosted like any
    /// other: the tiling Settings window is a tracked window
    /// (`OwnWindowTiling`), and a builder that skipped its
    /// process would prune it as closed the moment it was away.
    static func build(
        spaces: [NativeSpace],
        owners: [WindowID: pid_t],
        list: (SkyLight.SpaceID, _ includingParked: Bool) -> [WindowID]?
    ) -> DesktopCensus? {
        var hosts: [WindowID: Host] = [:]
        let shown = Set(
            spaces.filter { $0.isCurrent && $0.isUser }.map(\.id)
        )
        for space in spaces where space.isUser {
            guard let all = list(space.id, true),
                let up = list(space.id, false)
            else { return nil }
            let upSet = Set(up)
            for id in all {
                guard let pid = owners[id] else { continue }
                if let existing = hosts[id],
                    shown.contains(existing.space)
                {
                    continue
                }
                hosts[id] = Host(
                    space: space.id,
                    pid: pid,
                    isUp: upSet.contains(id)
                )
            }
        }
        return DesktopCensus(
            hosts: hosts,
            shown: shown,
            fullScreen: Set(spaces.filter { !$0.isUser }.map(\.id)),
            hiddenFullScreenHosts: hiddenFullScreenHosts(
                spaces: spaces,
                owners: owners,
                list: list
            )
        )
    }

    /// The windows each full-screen Space no display shows names
    /// as its own (`NativeSpace.fullScreenWindows`), never the
    /// toolbar windows it also hosts. One UP-list read per such
    /// Space, so a hidden app's window reads parked; a Space whose
    /// list cannot be read is skipped, not the census.
    private static func hiddenFullScreenHosts(
        spaces: [NativeSpace],
        owners: [WindowID: pid_t],
        list: (SkyLight.SpaceID, _ includingParked: Bool) -> [WindowID]?
    ) -> [WindowID: Host] {
        var hosts: [WindowID: Host] = [:]
        for space in spaces where !space.isUser && !space.isCurrent {
            guard !space.fullScreenWindows.isEmpty,
                let up = list(space.id, false).map(Set.init)
            else { continue }
            for id in space.fullScreenWindows where hosts[id] == nil {
                guard let pid = owners[id] else { continue }
                hosts[id] = Host(
                    space: space.id,
                    pid: pid,
                    isUp: up.contains(id)
                )
            }
        }
        return hosts
    }
}

/// The compositor's word on where ONE window is (#1146) — the
/// per-window sibling of `DesktopCensus`, read at a destroy.
public enum WindowSpaceReading: Sendable, Equatable {
    /// No SkyLight: nothing can be said.
    case unavailable
    /// Hosted on no Space at all.
    case gone
    case hosted(SkyLight.SpaceID)
}

extension NativeSpaces {
    /// The census against `spaces` — the caller's ONE topology
    /// reading, never re-read here. Nil where the per-Desktop
    /// list cannot be read: absent, not faked. Production reads
    /// it through `DesktopMemory.readCensus`, the one door a
    /// test pins (`DesktopCensusSeamTests`).
    public static func desktopCensus(
        spaces: [NativeSpace]
    ) -> DesktopCensus? {
        guard SkyLight.canListSpaceWindows else { return nil }
        return DesktopCensus.build(
            spaces: spaces,
            owners: AXHelper.allNormalWindowOwners()
        ) { space, parked in
            SkyLight.windows(on: space, includingParked: parked)?
                .map(WindowID.init)
        }
    }

    /// The per-window reading behind `DesktopMemory.readWindowSpace`
    /// (#1146): `nativeSpace(of:)` told apart from "cannot tell".
    public static func windowSpaceReading(
        of window: WindowID
    ) -> WindowSpaceReading {
        guard canReadWindowSpaces else { return .unavailable }
        return nativeSpace(of: window).map { .hosted($0) } ?? .gone
    }

    /// The Desktop raise gate's second read (#1410): whether the
    /// compositor hosts `window` on a Space some display shows —
    /// ANY of its Spaces, so an all-Desktops window (the Dock's
    /// "All Desktops", a `canJoinAllSpaces` panel) is shown
    /// wherever the user is. Nil where SkyLight cannot answer or
    /// the window is hosted nowhere, so the on-screen flag decides
    /// alone. Live per raise, never the switch handler's cache.
    /// Production reads it through `KiwiCore.windowIsOnShownDesktop`
    /// alone (`DesktopRaiseGateSeamTests`).
    public static func isOnShownDesktop(
        _ window: WindowID,
        reading topology: SpaceTopology
    ) -> Bool? {
        isOnShownDesktop(window, in: topology.allSpaces)
    }

    /// `isOnShownDesktop` against a topology the caller may share,
    /// read only once the window's hosts are known.
    static func isOnShownDesktop(
        _ window: WindowID,
        in spaces: () -> [NativeSpace]
    ) -> Bool? {
        guard let connection = SkyLight.connection,
            let hosts = SkyLight.windowSpaces(
                window.raw,
                connection: connection
            )
        else { return nil }
        return hostsShownSpace(hosts, in: spaces())
    }

    /// Whether any of `windows` is hosted only on Spaces no display
    /// shows (#2907): `isOnShownDesktop` over a batch, the topology
    /// read once; a window no read can place counts as shown.
    /// Production reads it through `DesktopMemory.readOffShown`
    /// alone (`HealStandDownSeamTests`).
    public static func anyOffShownDesktop(
        _ windows: [WindowID],
        reading topology: SpaceTopology
    ) -> Bool {
        var read: [NativeSpace]?
        let spaces = {
            if let read { return read }
            let fresh = topology.allSpaces()
            read = fresh
            return fresh
        }
        return windows.contains {
            isOnShownDesktop($0, in: spaces) == false
        }
    }

    /// The pure verdict behind `isOnShownDesktop`: nil for a
    /// window hosted nowhere or a topology naming no current
    /// Space, else whether any host is a display's current Space.
    /// Every current Space counts, a fullscreen one included — a
    /// raise there switches nothing — where `DesktopCensus.shown`
    /// narrows to user Desktops for its own away verdict.
    public static func hostsShownSpace(
        _ hosts: [SkyLight.SpaceID],
        in spaces: [NativeSpace]
    ) -> Bool? {
        guard !hosts.isEmpty else { return nil }
        let shown = spaces.filter(\.isCurrent).map(\.id)
        guard !shown.isEmpty else { return nil }
        return hosts.contains { shown.contains($0) }
    }

    /// Whether the per-window Space read can answer at all, so a
    /// nil `nativeSpace(of:)` means "hosted nowhere" rather than
    /// "cannot tell" (#1146). Residue: `SkyLight.windowSpace` also
    /// answers nil for a call that failed outright, which then
    /// reads as `closed` — accepted, since a closed window is the
    /// common case and the ledger cannot file what it cannot host.
    public static var canReadWindowSpaces: Bool {
        SkyLight.connection != nil
            && SkyLight.copySpacesForWindows != nil
    }
}
