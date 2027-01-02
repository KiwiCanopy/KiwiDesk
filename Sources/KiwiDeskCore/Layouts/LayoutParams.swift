import CoreGraphics
import Foundation

/// Where a new window lands in a space's flat window array
/// (`new_window_placement`).
public enum SpawnPlacement: String, Sendable, Codable, CaseIterable {
    /// Index 0 (master window).
    case first
    /// End of the array.
    case last
    /// Directly before the focused window.
    case beforeFocused = "before_focused"
    /// Directly after the focused window.
    case afterFocused = "after_focused"
}

public struct BspParams: Sendable, Equatable, Codable {
    public enum Strategy: String, Sendable, Codable, CaseIterable {
        /// Split the longer side (keeps windows square-ish).
        case longestSide = "longest_side"
        /// Alternate horizontal / vertical by depth.
        case alternating
    }

    /// How each region is cut. Defaults to `.alternating`
    /// (#1181).
    public var strategy: Strategy = .alternating
    /// Ratio of side-by-side splits (#56).
    public var splitRatioH: Double = 0.5
    /// Ratio of stacked top/bottom splits (#56).
    public var splitRatioV: Double = 0.5
    public var newWindowPlacement: SpawnPlacement = .afterFocused
    /// Per-space overrides resolved via `TilingSettings.resolvedBsp(for:)`.
    public var override: [SpaceID: BspOverride] = [:]

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case strategy
        case splitRatioH = "ratio_h"
        case splitRatioV = "ratio_v"
        case newWindowPlacement = "new_window_placement"
        case override
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )
        strategy =
            try container.decodeIfPresent(
                Strategy.self,
                forKey: .strategy
            ) ?? .alternating
        splitRatioH =
            try container.decodeIfPresent(
                Double.self,
                forKey: .splitRatioH
            ) ?? 0.5
        splitRatioV =
            try container.decodeIfPresent(
                Double.self,
                forKey: .splitRatioV
            ) ?? 0.5
        newWindowPlacement =
            try container.decodeIfPresent(
                SpawnPlacement.self,
                forKey: .newWindowPlacement
            ) ?? .afterFocused
        override =
            try container.decodeIfPresent(
                [SpaceID: BspOverride].self,
                forKey: .override
            ) ?? [:]
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(strategy, forKey: .strategy)
        try container.encode(splitRatioH, forKey: .splitRatioH)
        try container.encode(splitRatioV, forKey: .splitRatioV)
        try container.encode(
            newWindowPlacement,
            forKey: .newWindowPlacement
        )
        if !override.isEmpty {
            try container.encode(override, forKey: .override)
        }
    }
}

public struct ScrollingParams: Sendable, Equatable, Codable,
    AppBarHosting
{
    /// Viewport resting anchor for focused slot (#239, #753).
    public enum Anchor: String, Sendable, Codable, CaseIterable {
        /// Focused slot centred in the viewport.
        case center
        /// Flush against leading edge (left when horizontal, top when
        /// vertical).
        case start
        /// Flush against trailing edge (right when horizontal, bottom when
        /// vertical).
        case end
        /// Keep prior viewport offset and pan minimum needed to reveal focus
        /// (#66).
        case follow

        /// Whether the anchor keeps the row's extent on screen —
        /// `follow`'s promise alone; the three fixed anchors are
        /// absolute (#1388, `ScrollingAbsoluteAnchorTests`). The
        /// one home of that class: the offset's two arms and the
        /// preview read it here.
        public var keepsRowOnScreen: Bool {
            switch self {
            case .follow: return true
            case .center, .start, .end: return false
            }
        }
    }

    /// Axis along which columns/rows scroll.
    public enum Orientation: String, Sendable, Codable, CaseIterable {
        case horizontal
        case vertical
    }

    /// Which column a new window joins (#4619).
    public enum NewWindow: String, Sendable, Codable, CaseIterable {
        case ownTrack = "own_track"
        case focusedTrack = "focused_track"
    }

    /// Fixed slot size along scroll axis.
    public var slotSize: ScrollSize = .auto
    /// Where the focused column rests in the viewport (#239).
    public var anchor: Anchor = .follow
    public var orientation: Orientation = .horizontal
    /// Whether windows can share a column or row (#4619). Off, each
    /// has its own.
    public var sharedTracks = true
    /// Where a new window goes while columns can be shared.
    public var newWindow: NewWindow = .ownTrack

    /// Whether several columns stretch while they leave room (#4619).
    public var stretchesShortRow: Bool {
        fillWhenAlone && anchor.keepsRowOnScreen
    }

    /// Whether a new window shares the focused column (#4619).
    public var joinsFocusedColumn: Bool {
        sharedTracks && newWindow == .focusedTrack
    }
    /// Counts columns, or the windows inside the focused one under
    /// `.focusedTrack`.
    public var newWindowPlacement: SpawnPlacement = .afterFocused
    /// A single column takes the whole area rather than one slot
    /// (#1389), and under `follow` a row with room to spare stretches
    /// (#4619). Off keeps the slot size.
    public var fillWhenAlone = true
    public var appBar = LayoutAppBar()
    /// Per-space overrides resolved via
    /// `TilingSettings.resolvedScrolling(for:)`.
    public var override: [SpaceID: ScrollingOverride] = [:]

    public init() {}

    /// True while scroll axis runs horizontally (#293).
    public var axisIsHorizontal: Bool {
        orientation == .horizontal
    }

    private enum CodingKeys: String, CodingKey {
        case slotSize = "slot_size"
        case anchor
        case orientation
        case sharedTracks = "shared_tracks"
        case newWindow = "new_window"
        case newWindowPlacement = "new_window_placement"
        case fillWhenAlone = "fill_when_alone"
        case appBar = "app_bar"
        case override
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )
        slotSize =
            try container.decodeIfPresent(
                ScrollSize.self,
                forKey: .slotSize
            ) ?? .auto
        anchor =
            try container.decodeIfPresent(
                Anchor.self,
                forKey: .anchor
            ) ?? .follow
        orientation =
            try container.decodeIfPresent(
                Orientation.self,
                forKey: .orientation
            ) ?? .horizontal
        sharedTracks =
            try container.decodeIfPresent(
                Bool.self,
                forKey: .sharedTracks
            ) ?? true
        newWindow =
            try container.decodeIfPresent(
                NewWindow.self,
                forKey: .newWindow
            ) ?? .ownTrack
        newWindowPlacement =
            try container.decodeIfPresent(
                SpawnPlacement.self,
                forKey: .newWindowPlacement
            ) ?? .afterFocused
        fillWhenAlone =
            try container.decodeIfPresent(
                Bool.self,
                forKey: .fillWhenAlone
            ) ?? true
        appBar =
            try container.decodeIfPresent(
                LayoutAppBar.self,
                forKey: .appBar
            ) ?? LayoutAppBar()
        override =
            try container.decodeIfPresent(
                [SpaceID: ScrollingOverride].self,
                forKey: .override
            ) ?? [:]
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(slotSize, forKey: .slotSize)
        try container.encode(anchor, forKey: .anchor)
        try container.encode(orientation, forKey: .orientation)
        try container.encode(sharedTracks, forKey: .sharedTracks)
        try container.encode(newWindow, forKey: .newWindow)
        try container.encode(
            newWindowPlacement,
            forKey: .newWindowPlacement
        )
        try container.encode(fillWhenAlone, forKey: .fillWhenAlone)
        try container.encode(appBar, forKey: .appBar)
        if !override.isEmpty {
            try container.encode(override, forKey: .override)
        }
    }
}
