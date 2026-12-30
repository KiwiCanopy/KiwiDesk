import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Every Core read of a KiwiVision setting goes through the one
/// resolver, `VisionLook` (#2103 v3): a plain read beside it is
/// wrong only while a lens is on, which no plain-mode suite sees.
@Suite("KiwiVision look seam", .tags(.census))
struct VisionLookSeamTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    /// The flat live fields' home and the resolver's.
    private static let homes: Set<String> = [
        "Config/AppWideSettings.swift", "Config/VisionLook.swift",
    ]

    /// Single statements exempt beside the homes, blanked before the
    /// scan reads their file: the `gui.json` encoder writes the
    /// stored group whole, which is the store, not a drawn value.
    private static let exemptLines: [String: String] = [
        "Config/GuiConfig+Encoding.swift":
            "container.encode(appWide.vision, forKey: .kiwivision)",
        // The leaf catalogue's sample value (#4461).
        "Config/AppWideSettings+Keep.swift":
            "settings.visionMaximize = .full",
    ]

    /// Every flat live field a lens can override, read off the
    /// overrides by reflection, and the stored group itself, read
    /// whole or by member (`visionLenses` is a different word).
    /// The group clause sees the spelling `appWide.vision` only: a
    /// read through another receiver (`appWideStamp?.vision`, a
    /// local `wide.vision`) passes, and is review's.
    private static var needle: String {
        let fields = fieldNamesOf(VisionLens.Overrides()).map {
            "vision" + $0.prefix(1).uppercased() + $0.dropFirst()
        }
        return #"(?<!\$0)\.("# + fields.sorted().joined(separator: "|")
            + #")\b|appWide\.vision\b"#
    }

    private static func fieldNamesOf(_ value: Any) -> [String] {
        Mirror(reflecting: value).children.compactMap(\.label)
    }

    @Test("no Core file reads a KiwiVision setting beside the resolver")
    func oneDoor() throws {
        let core = Self.root.appendingPathComponent(
            "Sources/KiwiDeskCore"
        )
        var readers: [String] = []
        var scanned = 0
        for url in try SourceScan.censusSources(
            under: core
        ) {
            let path = url.path.replacingOccurrences(
                of: core.path + "/",
                with: ""
            )
            scanned += 1
            guard !Self.homes.contains(path) else { continue }
            var source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            if let line = Self.exemptLines[path] {
                // An exemption whose statement left is stale.
                #expect(source.contains(line), "\(path): \(line)")
                source = source.replacingOccurrences(of: line, with: "")
            }
            if source.range(
                of: Self.needle,
                options: .regularExpression
            ) != nil {
                readers.append(path)
            }
        }
        #expect(scanned > 100, "the scan reached Core")
        #expect(readers.isEmpty, "read through visionLook: \(readers)")
    }
}
