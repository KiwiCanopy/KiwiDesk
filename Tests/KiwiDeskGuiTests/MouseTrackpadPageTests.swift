import CoreGraphics
import Foundation
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The Mouse & Trackpad page (#4152 ▸ lane 5a): its cards' order,
/// its picture entries and how those grey.
@Suite("Mouse & Trackpad page")
struct MouseTrackpadPageTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let gestures =
        "Sources/KiwiDesk/Settings/Components/Gestures/"

    private static let page =
        "Sources/KiwiDesk/Settings/Sections/MouseTrackpadSection.swift"

    private static func source(_ path: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: root.appendingPathComponent(path),
                encoding: .utf8
            )
        )
    }

    private static func squash(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("every pointer sentence places its link")
    @MainActor
    func pointersPlaceTheirLink() {
        LocalizationManager.shared.select("en")
        let slot = CrossReferenceRow.linkSlot
        #expect(GesturesShelfEntries.springLinkProse.contains(slot))
    }

    /// Every entry is built from its item and anchored so a hit
    /// lands on it, and the page draws the items in their declared
    /// order, its cards by where the hand is.
    @Test("the entries are the items, in order, each anchored")
    func entriesAreTheItems() throws {
        var all = ""
        for path in [
            Self.page, Self.gestures + "GesturesShelfEntries.swift",
        ] {
            all += Self.squash(try Self.source(path))
        }
        var at: [GestureItem: String.Index] = [:]
        for item in GestureItem.allCases {
            let entry = try #require(
                all.range(of: "GestureEntry(.\(item.rawValue),"),
                "\(item) has no entry"
            )
            at[item] = entry.lowerBound
            let next =
                all.range(
                    of: "GestureEntry(",
                    range: entry.upperBound..<all.endIndex
                )?.lowerBound ?? all.endIndex
            #expect(
                all[entry.upperBound..<next].contains(
                    ".gestureAnchored(.\(item.rawValue))"
                ),
                "\(item) is not anchored"
            )
        }
        #expect(
            all.components(separatedBy: "GestureEntry(").count
                == GestureItem.allCases.count + 1
        )
        // Within a group, the items' order; across groups, the
        // page's.
        let items = GestureItem.allCases
        for (a, b) in zip(items, items.dropFirst()) where a.group == b.group {
            #expect(try #require(at[a]) < (try #require(at[b])), "\(a) \(b)")
        }
        let page = Self.squash(try Self.source(Self.page))
        let needles = [
            "Text(LayerScopeWords.noGestures(", "device:.mouse",
            "device:.trackpad", "HoverFocusCard(",
            "PointerFollowsFocusCard(",
            "SettingsSection(SettingsCatalog.mouseTrackpad"
                + ".gesturesOnWindows)",
            "SettingsSection(SettingsCatalog.mouseTrackpad"
                + ".gesturesOnShelf)",
            "GesturesShelfEntries(",
        ]
        let order = needles.compactMap { page.range(of: $0)?.lowerBound }
        #expect(order.count == needles.count && order == order.sorted())
        // Group order follows the items' declared groups.
        let ranks = GestureItem.allCases.compactMap {
            GestureItem.Group.allCases.firstIndex(of: $0.group)
        }
        #expect(ranks.count == items.count && ranks == ranks.sorted())
    }

    /// A reason is readable while what it explains is dimmed: the
    /// group greys nothing itself, and the entry greys its
    /// explainer, never the control below it.
    @Test("reasons and controls sit outside the grey")
    func reasonsSitOutsideTheGrey() throws {
        let group = try Self.source(
            Self.gestures + "GesturesShelfEntries.swift"
        )
        #expect(!group.contains("GreyOut("))
        #expect(!group.contains("offReasons"))
        #expect(!(try Self.source(Self.page)).contains("GreyOut("))
        let entry = Self.squash(
            try Self.source(Self.gestures + "GestureEntry.swift")
        )
        // One grey, built once and applied to the picture and the
        // sentence: never to the control, nor around the whole.
        #expect(entry.components(separatedBy: "GreyOut(").count == 2)
        #expect(
            entry.contains(
                "privatevardim:GreyOut{GreyOut(active:off)}"
            )
        )
        // The plate's chain and the sentence's each end on `dim`;
        // nothing after the control — through the end of the body
        // — carries it, so the control and the whole stay live.
        #expect(
            entry.contains(
                ".id(moving).accessibilityHidden(true)"
                    + ".dimsWhenDisabled().modifier(dim)"
            )
        )
        #expect(
            entry.contains(
                ".fixedSize(horizontal:false,vertical:true)"
                    + ".dimsWhenDisabled().modifier(dim)"
            )
        )
        let control = try #require(entry.range(of: "control()}"))
        let end = try #require(
            entry.range(
                of: "privatevardim:GreyOut",
                range: control.upperBound..<entry.endIndex
            )
        )
        #expect(!entry[control.upperBound..<end.lowerBound].contains("dim"))
    }

    /// The page suspends hotkeys and heals the Hyper remap before a
    /// recorder starts, as Shortcuts does, and never names its layer
    /// to one: a gesture's keys are no layer's chord.
    @Test("the page readies its recorders")
    func readiesRecorders() throws {
        let page = Self.squash(try Self.source(Self.page))
        for needle in [
            ".editsPickedLayer(of:model,with:coordinator)",
            ".recorderKeys(model)", ".environmentObject(coordinator)",
        ] {
            #expect(page.contains(needle), Comment(rawValue: needle))
        }
        #expect(!page.contains("keybindingLayerName,"))
        // The cards are the page column's own children, so each
        // takes its arrival step.
        #expect(page.contains("SettingsPageColumn{cards}"))
    }
}
