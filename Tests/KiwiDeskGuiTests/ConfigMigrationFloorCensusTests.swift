import Foundation
import Testing

@testable import KiwiDeskCore

/// Every stored shape's format history is a table a test reads
/// (#4008): its formats run 1 to `currentFormat` with no gap, and
/// every `ConfigMigration` floor sits in exactly one row of its
/// shape, the row whose format is the floor's value. A step whose
/// bump was dropped then has no row to join, whether its floor
/// sits past `currentFormat` or equal to an un-bumped one (#1020).
/// A shape the bundle carries owes a `SetupBundle` row for each of
/// its bumps past 1, joined by issue. Review's, since both pass: a
/// floor appended to a shipped row, and a floor named for another
/// shape whose row exists.
///
/// Reads the `static let` floors of `ConfigMigration+*.swift` and
/// the `MachineConfig.moves` table. A floor's shape is its name's
/// suffix. Unscanned: a floor not spelled `static … Format` in a
/// `ConfigMigration+` file, or a literal passed to `stampBelow`.
@Suite("Config migration floor census")
struct ConfigMigrationFloorCensusTests {
    private struct Floor {
        let file: String
        let name: String
        let value: Int?
    }

    private struct Shape {
        let suffix: String
        let current: Int
        let history: [FormatBump]
    }

    /// Below this the scan is reading nothing and every floor
    /// clause passes vacuously; removing an old step (#902) lowers
    /// it on purpose.
    private let minimumFloors = 28

    private let shapes: [Shape] = [
        Shape(
            suffix: "BundleFormat",
            current: SetupBundle.currentFormat,
            history: SetupBundle.history
        ),
        Shape(
            suffix: "GuiFormat",
            current: GuiConfig.currentFormat,
            history: GuiConfig.history
        ),
        Shape(
            suffix: "LookFormat",
            current: LookDocument.currentFormat,
            history: LookDocument.history
        ),
        Shape(
            suffix: "PaletteFormat",
            current: PaletteDocument.currentFormat,
            history: PaletteDocument.history
        ),
        Shape(
            suffix: "ProfileFormat",
            current: Profile.currentFormat,
            history: Profile.history
        ),
    ]

    /// Every `static let|var …Format` declaration; `value` is nil
    /// when it is not a bare integer literal, which the census
    /// refuses rather than skips.
    private func floors() throws -> [Floor] {
        let dir = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Config")
        let files = try FileManager.default
            .contentsOfDirectory(atPath: dir.path)
            .filter {
                $0.hasPrefix("ConfigMigration+") && $0.hasSuffix(".swift")
            }
        let declaration = try Regex(
            #"static (?:let|var) (\w+Format)\b([^\n]*)"#
        )
        let literal = try Regex(#"^\s*(?::\s*Int\s*)?=\s*(\d+)\s*$"#)
        return try files.sorted().flatMap { file in
            let source = try SourceScan.strippedSource(
                at: dir.appendingPathComponent(file)
            )
            return source.matches(of: declaration).compactMap {
                match -> Floor? in
                guard let name = match.output[1].substring
                else { return nil }
                let rest = match.output[2].substring ?? ""
                let digits = rest.wholeMatch(of: literal)?
                    .output[1].substring
                return Floor(
                    file: file,
                    name: String(name),
                    value: digits.flatMap { Int($0) }
                )
            }
        }
    }

    private func shape(for name: String) -> Shape? {
        shapes.first { name.hasSuffix($0.suffix) }
    }

    @Test("each history runs 1 to its current format, no gap")
    func historiesAreContiguous() {
        for shape in shapes {
            #expect(
                shape.history.map(\.format)
                    == Array(1...shape.current),
                "\(shape.suffix): history does not run 1 to \(shape.current)"
            )
        }
    }

    @Test("every floor sits in exactly one row, at its own format")
    func floorsJoinTheirRows() throws {
        let found = try floors()
        #expect(found.count >= minimumFloors, "\(found.count) floors")
        for floor in found {
            let value = try #require(
                floor.value,
                "\(floor.file): \(floor.name) is not an integer literal"
            )
            let shape = try #require(
                shape(for: floor.name),
                "\(floor.file): \(floor.name) ends in no shape suffix"
            )
            let rows = shape.history.filter {
                $0.floors.contains(floor.name)
            }
            #expect(
                rows.map(\.format) == [value],
                """
                \(floor.file): \(floor.name) = \(value) is in rows \
                \(rows.map(\.format)); add a history row for its \
                bump and name the floor there
                """
            )
        }
    }

    @Test("every carried shape's bump has a bundle row")
    func carriedBumpsReachTheBundle() {
        let bundled = Set(SetupBundle.history.compactMap(\.issue))
        for shape in shapes where shape.suffix != "BundleFormat" {
            for row in shape.history where row.format > 1 {
                guard let issue = row.issue else { continue }
                #expect(
                    bundled.contains(issue),
                    """
                    \(shape.suffix) \(row.format): #\(issue) has \
                    no bundle row
                    """
                )
            }
        }
    }

    @Test("every floor a row names exists")
    func rowsNameRealFloors() throws {
        let names = Set(try floors().map(\.name))
        for shape in shapes {
            for row in shape.history {
                for name in row.floors {
                    #expect(
                        names.contains(name) && name.hasSuffix(shape.suffix),
                        "\(shape.suffix) \(row.format): no floor \(name)"
                    )
                }
            }
        }
    }

    @Test("no machine-leaf move sits past the formats it strips at")
    func movesWithinCurrentFormats() {
        #expect(!MachineConfig.moves.isEmpty)
        for move in MachineConfig.moves {
            #expect(
                move.guiFormat <= GuiConfig.currentFormat,
                "\(move.keys): gui \(move.guiFormat)"
            )
            #expect(
                move.bundleFormat <= SetupBundle.currentFormat,
                "\(move.keys): bundle \(move.bundleFormat)"
            )
        }
    }
}
