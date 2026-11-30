import Foundation
import Testing

/// A profile knows several screen counts since #3644, so its count is
/// no longer one set's length: a reader asks `Profile.knows(count:)`
/// or `screenCounts`, and a set of one count through `sets(count:)`.
/// This scan reds, in either source tree, the two shapes that read a
/// profile's count off one set — `monitorSets.first` with no search
/// closure after it, and `monitorSets[0]` — and the retired
/// `monitorCount` name in any spelling, after stripping comments and
/// whitespace. A search, `monitorSets.first { … }` or
/// `first(where:)`, finds a set and is spared. A set read through
/// another name (`let sets = profile.monitorSets; sets.first`), a
/// `max()` over the sets' lengths or a count read off `sets(count:)`
/// is review's.
@Suite("A profile's count is never one set's (#3644)")
struct ScreenCountReaderCensusTests {
    @Test("no reader takes the first set, nor the retired name")
    func noFirstSetReader() throws {
        let repo = SourceScan.repoRoot(from: #filePath)
        var files: [URL] = []
        for tree in ["Sources/KiwiDeskCore", "Sources/KiwiDesk"] {
            files += try SourceScan.swiftSources(
                under: repo.appendingPathComponent(tree)
            )
        }
        #expect(files.count > 100, "the scan found the trees")
        let reader = try NSRegularExpression(
            pattern: #"monitorSets\??\.first(?![A-Za-z{]|\(where:)|"#
                + #"monitorSets\??\[0\]|\bmonitorCount\b|MonitorCount\b"#
        )
        var found: [String] = []
        for file in files {
            for line in try SourceScan.strippedSource(at: file)
                .split(separator: "\n")
            {
                let text = String(line.filter { !$0.isWhitespace })
                let range = NSRange(text.startIndex..., in: text)
                if reader.firstMatch(in: text, range: range) != nil {
                    found.append("\(file.lastPathComponent): \(text)")
                }
            }
        }
        #expect(found.isEmpty, "\(found)")
    }

    @Test("the needle sees each shape it names")
    func needleSeesTheShapes() throws {
        let reader = try NSRegularExpression(
            pattern: #"monitorSets\??\.first(?![A-Za-z{]|\(where:)|"#
                + #"monitorSets\??\[0\]|\bmonitorCount\b|MonitorCount\b"#
        )
        let hit = { (text: String) in
            reader.firstMatch(
                in: text,
                range: NSRange(text.startIndex..., in: text)
            ) != nil
        }
        #expect(hit("p.monitorSets.first?.monitors.count"))
        #expect(hit("p.monitorSets[0].monitors"))
        #expect(hit("p.monitorSets?.first.map(f)"))
        #expect(hit("p.monitorCount==2"))
        #expect(hit("profiles.currentMonitorCount"))
        #expect(!hit("p.monitorSets.first{$0.matches(x)}"))
        #expect(!hit("p.monitorSets.first(where:{$0.matches(x)})"))
        #expect(!hit("p.monitorSets.firstIndex(where:{$0.matches(x)})"))
    }
}
