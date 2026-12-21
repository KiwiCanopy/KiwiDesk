import Foundation

/// One core's reading of the WindowServer's Space topology (#4171):
/// Core's only door to the `NativeSpaces` topology reads, held on
/// `DesktopMemory.topology`. A DEBUG pin answers for its own core
/// alone; an unpinned read falls through to `NativeSpaces`, which
/// reads the live WindowServer. `@MainActor` like every core.
public struct SpaceTopology {
    #if DEBUG
        /// Every Space, in Mission Control order.
        public var pinnedSpaces: [NativeSpace]?
        /// The active Space.
        public var pinnedActiveSpace: SkyLight.SpaceID?
        /// The main display's UUID.
        public var pinnedMainUUID: String?
        /// A display's current Space, by display UUID.
        public var pinnedCurrentSpace: ((String) -> SkyLight.SpaceID?)?
        /// The active Desktop's number, for both readers: pinning
        /// one but not the other reads the host through the
        /// unpinned one (#523).
        public var pinnedDesktopNumber: Int?

        /// Whether a pin states a topology `desktopSnapshot` reads.
        public var isPinned: Bool {
            pinnedSpaces != nil || pinnedActiveSpace != nil
                || pinnedMainUUID != nil || pinnedDesktopNumber != nil
        }
    #endif

    public init() {}

    /// All Spaces across all displays.
    public func allSpaces() -> [NativeSpace] {
        #if DEBUG
            if let pinnedSpaces { return pinnedSpaces }
        #endif
        return NativeSpaces.allSpaces()
    }

    /// The active Space, or nil without SkyLight.
    public func activeSpaceID() -> SkyLight.SpaceID? {
        #if DEBUG
            if let pinnedActiveSpace { return pinnedActiveSpace }
        #endif
        return NativeSpaces.activeSpaceID()
    }

    /// The current Space of the display `displayUUID` names.
    public func currentSpace(displayUUID: String) -> SkyLight.SpaceID? {
        #if DEBUG
            if let pinnedCurrentSpace {
                return pinnedCurrentSpace(displayUUID)
            }
        #endif
        return NativeSpaces.currentSpace(displayUUID: displayUUID)
    }

    /// The UUID of the main display (with the menu bar).
    public func mainDisplayUUID() -> String? {
        #if DEBUG
            if let pinnedMainUUID { return pinnedMainUUID }
        #endif
        return NativeSpaces.mainDisplayUUID()
    }

    /// The Mission Control number of the active main Desktop.
    public func activeDesktopNumber() -> Int? {
        #if DEBUG
            if let pinnedDesktopNumber { return pinnedDesktopNumber }
            if let global = NativeSpaces.activeDesktopNumberOverride {
                return global
            }
        #endif
        return desktopSnapshot().authority
    }

    /// The topology snapshot that decides the authority (#888).
    public func desktopSnapshot() -> DesktopSnapshot {
        let spaces = allSpaces()
        let uuid = mainDisplayUUID()
        let current = [String: SkyLight.SpaceID](
            spaces.filter(\.isCurrent).map { ($0.displayUUID, $0.id) },
            uniquingKeysWith: { first, _ in first }
        )
        let mainCurrent = uuid.flatMap { current[$0] } ?? activeSpaceID()
        return DesktopSnapshot(
            authority: authority(uuid, current, spaces),
            mainUUID: uuid,
            mainCurrentSpace: mainCurrent,
            currentSpaces: current,
            spaces: spaces
        )
    }

    private func authority(
        _ uuid: String?,
        _ current: [String: SkyLight.SpaceID],
        _ spaces: [NativeSpace]
    ) -> Int? {
        #if DEBUG
            if let pinnedDesktopNumber { return pinnedDesktopNumber }
            if let global = NativeSpaces.activeDesktopNumberOverride {
                return global
            }
        #endif
        if let uuid, let id = current[uuid] {
            return NativeSpaces.number(of: id, in: spaces)
        }
        return activeSpaceNumber()
    }

    /// The global Mission Control number of the active Space: the
    /// main display's only where the topology cannot name the main
    /// display (#888, `DesktopAuthorityRoutingTests`).
    private func activeSpaceNumber() -> Int? {
        guard let id = activeSpaceID() else { return nil }
        return NativeSpaces.number(of: id, in: allSpaces())
    }
}
