import CoreGraphics
import Foundation

@testable import KiwiDeskCore

/// A fixture that sets *every* `SpaceBarStyle` field to a
/// non-default value, shared by the JSON round-trip and the
/// reflection guards in `SpaceBarParityTests` — the same single
/// mirror-to-keep-honest shape as `AppBarFixtures` (AGENTS.md
/// §5).
enum SpaceBarFixtures {
    static func everyField() -> SpaceBarStyle {
        var style = SpaceBarStyle()
        style.reserve = false
        style.visibility = .auto
        style.edge = .left
        style.edgeOverride = ["1/1": .right]
        style.visibilityOverride = ["1/1#1": .hidden]
        style.glyphSpan = 8
        style.glyphGap = 3
        style.inactiveContent = .count
        style.itemLabel = .layout
        style.frontAppTitleCap = 40
        style.activeIndicator = .edgeMark
        style.activeDimFactor = 0.7
        style.showFrontApp = true
        style.showLineup = false
        style.hideEmpty = true
        style.groupAdjacentWindows = false
        style.stickyBadge = false
        style.springDelay = 1000
        style.focusedItemColor = "#030303"
        style.focusedHighlightColor = "#040404"
        return style
    }
}
