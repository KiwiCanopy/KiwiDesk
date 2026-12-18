import Foundation
import Testing

/// A profile knows several screen counts since #3644, so its count is
/// no longer one set's length: a reader asks `Profile.knows(count:)`,
/// a set of one count comes through `sets(count:)`, and a reader
/// naming one count takes `filingCount(connected:)` or the GUI's
/// `ProfileSummary.shownCount(connected:)`. This scan reds, in either
/// source tree, the shapes that read a profile's count off one set —
/// `monitorSets.first` or `.last` with no search closure after it,
/// `monitorSets[0]` — an element picked from the counts (`min`,
/// `max`, `first`, `last` or a `sorted()` end on `screenCounts`,
/// `currentScreenCounts` or a summary's `counts`) outside the two
/// files that own the collapse, each spared whole — and the retired
/// `monitorCount` name in any spelling. Comments are
/// stripped and whitespace around `.` and `?` is joined, so a chain
/// split across lines is read whole. A search, `monitorSets.first
/// { … }` or `last(where:)`, finds a set and is spared. A set or a
/// count set read through another name (`let sets =
/// profile.monitorSets; sets.first`) or a `max()` over the sets'
/// lengths is review's.
@Suite("A profile's count is never one set's (#3644)", .tags(.census))
struct ScreenCountReaderCensusTests {
    static let setReader =
        #"monitorSets\??\.first(?!\s*\{|[A-Za-z]|\(where:)|"#
        + #"monitorSets\??\.last(?!\s*\{|[A-Za-z]|\(where:)|"#
        + #"monitorSets\??\[0\]|"#
        + #"\bmonitorCount\b|MonitorCount\b"#

    static let countPicker =
        #"(\bscreenCounts|ScreenCounts|\.counts)\??\."#
        + #"(sorted\(\)(\.(first|last)(?![A-Za-z])|\[)|"#
        + #"(min|max|first|last)(?![A-Za-z]))"#

    /// The files that own the one collapse of a count set.
    static let collapseOwners: Set<String> = [
        "Profile+MonitorSets.swift",
        "SettingsModel+Profiles.swift",
    ]

    /// `source` with whitespace around `.` and `?` removed, so a
    /// member chain reads as one run however it is wrapped.
    static func joined(_ source: String) -> String {
        source.replacingOccurrences(
            of: #"\s*([.?])\s*"#,
            with: "$1",
            options: .regularExpression
        )
    }

    static func hits(
        _ pattern: String,
        in text: String
    ) throws -> [String] {
        let regex = try NSRegularExpression(pattern: pattern)
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap {
            Range($0.range, in: text).map { String(text[$0]) }
        }
    }

    @Test("no reader takes one set's count, nor picks one count")
    func noFirstSetReader() throws {
        let repo = SourceScan.repoRoot(from: #filePath)
        var files: [URL] = []
        for tree in ["Sources/KiwiDeskCore", "Sources/KiwiDesk"] {
            files += try SourceScan.censusSources(
                under: repo.appendingPathComponent(tree)
            )
        }
        #expect(files.count > 100, "the scan found the trees")
        #expect(
            Self.collapseOwners.allSatisfy { owner in
                files.contains { $0.lastPathComponent == owner }
            },
            "every collapse owner is in the trees"
        )
        var found: [String] = []
        for file in files {
            let name = file.lastPathComponent
            let text = Self.joined(try SourceScan.strippedSource(at: file))
            for hit in try Self.hits(Self.setReader, in: text) {
                found.append("\(name): \(hit)")
            }
            guard !Self.collapseOwners.contains(name) else { continue }
            for hit in try Self.hits(Self.countPicker, in: text) {
                found.append("\(name): \(hit)")
            }
        }
        #expect(found.isEmpty, "\(found)")
    }

    @Test("the needles see each shape they name")
    func needleSeesTheShapes() throws {
        let set = { (text: String) in
            try !Self.hits(Self.setReader, in: Self.joined(text)).isEmpty
        }
        let pick = { (text: String) in
            try !Self.hits(Self.countPicker, in: Self.joined(text)).isEmpty
        }
        #expect(try set("p.monitorSets.first?.monitors.count"))
        #expect(try set("p.monitorSets\n    .first?\n    .monitors"))
        #expect(try set("p.monitorSets.last?.monitors.count"))
        #expect(try set("p.monitorSets[0].monitors"))
        #expect(try set("p.monitorSets?.first.map(f)"))
        #expect(try set("p.monitorCount == 2"))
        #expect(try set("profiles.currentMonitorCount"))
        #expect(try !set("p.monitorSets.first { $0.matches(x) }"))
        #expect(try !set("p.monitorSets.first(where: { $0.matches(x) })"))
        #expect(try !set("p.monitorSets.firstIndex(where: { f($0) })"))
        #expect(try !set("p.monitorSets.lastIndex(where: { f($0) })"))
        #expect(try !set("p.monitorSets.last { $0.matches(x) }"))
        #expect(try !set("p.monitorSets.last(where: { f($0) })"))
        #expect(try pick("p.screenCounts.min()"))
        #expect(try pick("p.screenCounts\n    .max() ?? 0"))
        #expect(try pick("summary.counts.first"))
        #expect(try pick("summary.counts?.last"))
        #expect(try pick("profiles.currentScreenCounts?.max()"))
        #expect(try pick("p.screenCounts.sorted().first"))
        #expect(try pick("p.screenCounts.sorted()[0]"))
        #expect(try !pick("p.screenCounts.sorted()"))
        #expect(try !pick("p.screenCounts.contains(2)"))
        #expect(try !pick("snapshot.counts.retiles"))
        #expect(try !pick("p.screenCounts.minimum"))
    }
}
