import AppKit

/// Manages per-display `AppBarOverlay` instances and event routing (#16,
/// #293).
@MainActor
public final class AppBarManager {
    /// Resolved bar configuration and geometry for one area
    /// (#3517): an unsplit screen is its one area.
    public struct Bar {
        public let placement: PlacementID
        /// The physical screen the area is part of.
        public var display: DisplayID { placement.display }
        public let space: SpaceID
        public let items: [AppBarOverlay.Item]
        public let activeIndex: Int?
        public let strip: CGRect
        /// The resolved style with absolute bar edge (#293).
        public let style: AppBarLook
        /// The length a slot's quarter cap is measured on — the
        /// whole shelf's, so sharing the shelf with the Space
        /// Bar does not shrink the slots (#1517).
        public let capAxis: CGFloat

        public init(
            placement: PlacementID,
            space: SpaceID,
            items: [AppBarOverlay.Item],
            activeIndex: Int?,
            strip: CGRect,
            style: AppBarLook,
            capAxis: CGFloat
        ) {
            self.placement = placement
            self.space = space
            self.items = items
            self.activeIndex = activeIndex
            self.strip = strip
            self.style = style
            self.capAxis = capAxis
        }
    }

    /// Click-to-focus hook; wired to `KiwiCore.focusWindow`.
    public var onSelect: @MainActor (WindowID) -> Void = { _ in }
    /// The items' Core answers (#1514) — set at bootstrap.
    let itemActions = AppBarItemActions()
    /// Drag reorder hook (space, from slot, to slot); wired to
    /// `KiwiCore.moveBarItem`.
    public var onMove: @MainActor (SpaceID, Int, Int) -> Void = {
        _,
        _,
        _ in
    }

    private var overlays: [PlacementID: AppBarOverlay] = [:]
    /// The Reduce transparency observer `KiwiCore` wires in
    /// `start()` for BOTH bars (#1374); homed here rather than on
    /// `KiwiCore`, whose file sits at the §2.1 ceiling.
    var transparencyObserver: NSObjectProtocol?
    /// The font-set observer (#1681), homed here for the same
    /// reason.
    var fontSetObserver: NSObjectProtocol?
    /// The bars actually painted after `sync`'s filter — the one
    /// source for anything that must sit clear of a bar (#242).
    private var shownBars: [Bar] = []

    /// The shelf's context menus (#1518), set by Core at bootstrap.
    weak var contextMenus: BarContextMenus?

    public init() {}

    /// Displays currently showing an app bar.
    public var shownDisplays: Set<DisplayID> {
        Set(overlays.filter { $0.value.isVisible }.keys.map(\.display))
    }

    /// Drops the overlays of areas outside `live` — the connected
    /// ones, and those whose shelf is still fading, which the
    /// caller adds; an area still live keeps its hidden overlay
    /// (#1838).
    public func retire(except live: Set<PlacementID>) {
        for (id, overlay) in overlays where !live.contains(id) {
            overlay.hide()
            overlays[id] = nil
        }
    }

    /// Painted app bar strips across all displays (#242, QA 2026-07-19).
    public var shownStrips: [(space: SpaceID, strip: CGRect, edge: AppBarEdge)]
    {
        shownBars.map {
            (
                space: $0.space,
                strip: $0.strip,
                edge: $0.style.edge
            )
        }
    }

    /// True when a painted bar is currently rendering or
    /// announcing `id`'s title (#670, 2026-08-20). Deliberately
    /// NOT gated on the edge (#937): an icon-only vertical bar
    /// still builds its accessibility label from the title, and
    /// an announced-stale title is as wrong as a drawn-stale one.
    /// A `count > 1` group draws its APP NAME, never a member's
    /// title, so a group is not a consumer.
    public func showsTitle(of id: WindowID) -> Bool {
        shownBars.contains { bar in
            bar.items.contains {
                $0.id == id && $0.count == 1
            }
        }
    }

    /// Painted app bar strips covering `space`.
    public func strips(
        forSpace space: SpaceID
    ) -> [(strip: CGRect, edge: AppBarEdge)] {
        shownStrips
            .filter { $0.space == space }
            .map { (strip: $0.strip, edge: $0.edge) }
    }

    /// Synchronizes painted overlays with `bars`, hiding the
    /// overlay of a display with no bar. Hidden, never dropped: the
    /// section's root keeps its place on its shelf, so a bar
    /// coming back is the same section re-shown rather than a new
    /// one joining (#1838).
    public func sync(_ bars: [Bar]) {
        let valid = bars.filter {
            !$0.items.isEmpty
                && $0.strip.width >= 1 && $0.strip.height >= 1
        }
        shownBars = valid
        let wanted = Set(valid.map(\.placement))
        for (id, overlay) in overlays where !wanted.contains(id) {
            overlay.hide()
        }
        for bar in valid {
            overlay(for: bar.placement).show(bar)
        }
    }

    /// The section an area's shelf places, while it shows (#1517).
    func shownOverlay(on placement: PlacementID) -> AppBarOverlay? {
        guard let overlay = overlays[placement], overlay.isVisible
        else { return nil }
        return overlay
    }

    #if DEBUG
        /// Test seam: the overlay of `display`'s first area that
        /// has one — on an unsplit screen, its one bar.
        func overlayForTesting(
            _ display: DisplayID
        ) -> AppBarOverlay? {
            overlays.filter { $0.key.display == display }
                .min { $0.key.area < $1.key.area }?.value
        }

        /// Test seam: the shown section of `display`'s first area
        /// that shows one.
        func shownOverlay(on display: DisplayID) -> AppBarOverlay? {
            overlays.filter { $0.key.display == display }
                .sorted { $0.key.area < $1.key.area }
                .first { $0.value.isVisible }?.value
        }

        /// Test seam: every area's overlay.
        var overlaysForTesting: [PlacementID: AppBarOverlay] {
            overlays
        }

        /// Test seam: bars accepted by last `sync` (`BarTitleRefreshTests`).
        var shownBarsForTesting: [Bar] { shownBars }
    #endif

    private func overlay(for placement: PlacementID) -> AppBarOverlay {
        if let existing = overlays[placement] { return existing }
        let overlay = AppBarOverlay()
        overlay.itemActions = itemActions
        overlay.contextMenus = contextMenus
        overlay.onSelect = { [weak self] id in
            self?.onSelect(id)
        }
        overlay.onMove = { [weak self] from, to in
            guard let self,
                let space = self.overlays[placement]?.lastShown?.space
            else { return }
            self.onMove(space, from, to)
        }
        overlays[placement] = overlay
        return overlay
    }
}

extension AppBarOverlay {
    /// Shows `bar` as placed: the live manager's draw and a look
    /// card's alike (#3777).
    func show(_ bar: AppBarManager.Bar) {
        show(
            items: bar.items,
            activeIndex: bar.activeIndex,
            strip: bar.strip,
            style: bar.style,
            capAxis: bar.capAxis,
            space: bar.space
        )
    }
}
