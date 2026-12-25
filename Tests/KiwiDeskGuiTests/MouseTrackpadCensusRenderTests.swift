import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Mouse & Trackpad's order lists are the census (#4152 ▸ lane 5a):
/// every key placed there is in exactly the list of its container and
/// tier. Only the Trackpad card's foot walks its list; the rest are
/// drawn by hand, so their lists hold membership alone.
@Suite("Mouse & Trackpad render ↔ census parity")
struct MouseTrackpadCensusRenderTests {
    private static let lists:
        [(SettingsContainer, SettingTier, [SettingKey])] = [
            (.mouseGestures, .atRest, MouseTrackpadRowOrder.mouse),
            (.trackpadGestures, .atRest, MouseTrackpadRowOrder.trackpad),
            (.hoverFocus, .atRest, MouseTrackpadRowOrder.hoverFocus),
            (.hoverFocus, .showMore, MouseTrackpadRowOrder.hoverFocusMore),
            (
                .pointerFollowsFocus, .atRest,
                MouseTrackpadRowOrder.followsFocus
            ),
        ]

    @Test("each list is its container's tier")
    func listsAreTheCensus() {
        for (container, tier, rows) in Self.lists {
            let census = SettingKey.allCases.filter {
                $0.placement.area == .mouseTrackpad
                    && $0.placement.container == container
                    && $0.placement.tier == tier
            }
            #expect(!rows.isEmpty)
            #expect(Set(rows) == Set(census), "\(container) \(tier)")
            #expect(rows.count == census.count)
        }
    }

    @Test("no row of the page is outside the lists")
    func everyRowIsListed() {
        let placed = SettingKey.allCases.filter {
            $0.placement.area == .mouseTrackpad
        }
        let listed = Self.lists.flatMap(\.2)
        #expect(Set(placed) == Set(listed))
        #expect(placed.count == listed.count)
    }

    /// Nothing checks a bespoke row reaches the screen but this: the
    /// Trackpad card's foot draws an arm for each of its rows.
    @Test("the Trackpad foot draws each of its rows")
    @MainActor
    func footDrawsItsRows() throws {
        let foot = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Gestures/"
                    + "GestureTrackpadFoot.swift"
            )
        )
        #expect(!GestureTrackpadFoot.rows.isEmpty)
        for case .shortcuts(let key) in GestureTrackpadFoot.rows {
            #expect(foot.contains("case .shortcuts(.\(key)):"), "\(key)")
        }
    }
}
