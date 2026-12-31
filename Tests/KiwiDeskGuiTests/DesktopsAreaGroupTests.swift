import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The Spaces side on a split screen (#3572 rulings 2–5): the
/// selection opens on the shown line of the area KiwiHub opened
/// over, ↑↓ walk lines across groups with no stop on a header,
/// VoiceOver names the area on each line, and each column draws its
/// groups under their names with the unfiled line last.
@Suite("Spaces side area groups (#3572)")
@MainActor
struct DesktopsAreaGroupTests {
    typealias T = DesktopsStateTests

    static func area(
        _ id: Int,
        _ lines: Range<Int>,
        here: Bool
    ) -> DesktopOverview.Area {
        DesktopOverview.Area(
            key: ScreenAreaKey(fingerprint: "Wide:3440x1440", areaID: id),
            name: id == 1 ? "Chat" : nil,
            position: id == 0 ? [.left] : [.right],
            isHere: here,
            lines: lines
        )
    }

    /// One split screen: Spaces 6 and 3 on the
    /// left (3 shown), 4 (shown) and 5 on the right, then the
    /// unfiled line.
    static func overview(hereRight: Bool) -> DesktopOverview {
        let lines = [
            T.line("6", []),
            T.line("3", [], shown: true),
            T.line("4", [T.window(1, "Mail")], shown: true),
            T.line("5", []),
            DesktopOverview.SpaceLine(
                space: nil,
                mode: nil,
                isShown: false,
                marker: nil,
                windows: [T.window(2, "Notes")],
                lastFocused: nil
            ),
        ]
        let screen = DesktopOverview.Screen(
            display: DisplayID(2),
            name: "Wide",
            isMain: true,
            isHere: true,
            spaces: lines,
            areas: [
                area(0, 0..<2, here: !hereRight),
                area(1, 2..<4, here: hereRight),
            ]
        )
        return DesktopOverview(screens: [screen], yours: nil)
    }

    @Test("the selection opens on the here area's shown line")
    func opensOnTheHereArea() {
        let right = T.state(Self.overview(hereRight: true))
        #expect(right.place == DesktopsPlace(screen: 0, line: 2))
        let left = T.state(Self.overview(hereRight: false))
        #expect(left.place == DesktopsPlace(screen: 0, line: 1))
    }

    @Test("↑↓ walk every line across groups, unfiled last")
    func stepsAcrossGroups() {
        var state = T.state(Self.overview(hereRight: false))
        var lines: [Int] = []
        for _ in 0..<5 {
            _ = state.press(.step(1), repeated: false)
            lines.append(state.place?.line ?? -1)
        }
        #expect(lines == [2, 3, 4, 0, 1])
    }

    @Test("VoiceOver names the area on each line")
    func spokenNamesTheArea() {
        LocalizationManager.shared.select("en")
        let overview = Self.overview(hereRight: true)
        func spoken(
            _ line: Int,
            _ overview: DesktopOverview
        ) -> String {
            let state = T.state(overview)
            let place = DesktopsPlace(screen: 0, line: line)
            return DesktopsText.spoken(
                state.line(place)!,
                at: place,
                in: state
            )
        }
        #expect(
            spoken(2, overview) == "Space 4, shown, Chat, Wide, windows: 1"
        )
        #expect(
            spoken(1, overview) == "Space 3, shown, Left, Wide, windows: 0"
        )
        // A nameless area speaks no empty name.
        let nameless = DesktopOverview.Screen(
            display: DisplayID(2),
            name: "Wide",
            isMain: true,
            isHere: true,
            spaces: overview.screens[0].spaces,
            areas: [
                DesktopOverview.Area(
                    key: ScreenAreaKey(fingerprint: "Wide:3440x1440"),
                    name: nil,
                    position: nil,
                    isHere: true,
                    lines: 0..<4
                )
            ]
        )
        #expect(
            spoken(1, DesktopOverview(screens: [nameless], yours: nil))
                == "Space 3, shown, Wide, windows: 0"
        )
        // The unfiled line is in no area.
        #expect(
            spoken(4, overview) == "Not in a Space yet, Wide, windows: 1"
        )
    }

    @Test("a column draws each group under its name, then the rest")
    func columnDrawsTheGroups() throws {
        let source = try SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/DesktopColumnView.swift"
                )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(
            source.contains(
                "ForEach(column.areas.indices,id:\\.self){indexin"
                    + "group(column.areas[index])}"
                    + "ForEach(loose,id:\\.self){line($0).id(lineID($0))}"
            )
        )
        #expect(
            source.contains(
                "column.spaces.indices.filter{column.area(of:$0)==nil}"
            )
        )
        // The header is spoken on the group, never on its own.
        #expect(
            source.contains(
                ".frame(height:DesktopsGeometry.areaHeight)"
                    + ".accessibilityHidden(true)"
            )
        )
        #expect(
            source.contains(
                ".accessibilityElement(children:.contain)"
                    + ".accessibilityLabel(DesktopsText.area(area)??\"\")"
            )
        )
    }

    @Test("no screen says here; main stays")
    func hereCaptionDropped() throws {
        let source = try SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Jump/DesktopsSideView.swift"
                )
        )
        #expect(!source.contains("isHere"))
        #expect(source.contains("DesktopsText.main"))
    }
}
