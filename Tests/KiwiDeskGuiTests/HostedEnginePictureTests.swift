import Foundation
import Testing

/// **A hosted Core overlay view is an engine picture** (#1645,
/// gui-colour.md ▸ This tree draws glass through one modifier). This
/// tree's own glass is untinted chrome through `glassChrome(in:)`;
/// a Core view it hosts may carry the engine's tinted glass,
/// because it IS the surface the product draws. The SwiftUI glass
/// scan cannot see inside a hosted view, so this suite is the
/// register of which ones may.
///
/// **Stated limit:** a hosted type is read off each `makeNSView`'s
/// declared return type. A representable that returns a generic
/// `NSView` built by a helper in another file hides the Core view
/// it wraps, and this scan cannot follow that helper. Glass a
/// hosted view reaches only through the overlays it nests is
/// invisible to the glass needle too, so `nestedGlassHosts` lists
/// those by hand and the scan holds only that each is hosted.
@Suite("Hosted engine pictures (#1645)", .tags(.census))
struct HostedEnginePictureTests {
    /// Core views this tree may host that draw glass, each with its
    /// ruling — the one copy of who is exempt from #1295's
    /// untinted rule.
    private static let glassHosts: [String: String] = [:]

    /// Core views this tree hosts whose glass comes from the live
    /// overlays they nest, each with its ruling.
    private static let nestedGlassHosts: [String: String] = [
        "HostedShelfView":
            "a look card's shelf is the desk's (#3777)"
    ]

    private static var repo: URL {
        SourceScan.repoRoot(from: #filePath)
    }

    /// The Core types every `makeNSView` in `source` returns.
    static func hostedTypes(in source: String) -> [String] {
        let needle = "func makeNSView(context: Context) -> "
        var types: [String] = []
        var rest = source[...]
        while let hit = rest.range(of: needle) {
            types.append(
                String(
                    rest[hit.upperBound...].prefix {
                        $0.isLetter || $0.isNumber
                    }
                )
            )
            rest = rest[hit.upperBound...]
        }
        return types
    }

    /// Whether `source` declares `type` as a whole word — a class
    /// or an extension of it, never a longer name that starts with
    /// it.
    static func declares(_ type: String, in source: String) -> Bool {
        // The pattern spells `type` literally; skip the regex where
        // the text is absent.
        guard source.contains(type) else { return false }
        let pattern =
            "\\b(class|extension)\\s+"
            + NSRegularExpression.escapedPattern(for: type)
            + "\\b"
        return source.range(of: pattern, options: .regularExpression)
            != nil
    }

    /// Core files declaring `type`.
    private static func coreSources(
        declaring type: String
    ) throws -> [String] {
        try SourceScan.censusSources(
            under: repo.appendingPathComponent("Sources/KiwiDeskCore")
        )
        .map { try SourceScan.strippedSource(at: $0) }
        .filter { declares(type, in: $0) }
    }

    /// Whether Core's `type` draws glass itself. A view drawing it
    /// through the shared plate view counts as one minting it (#3583).
    private static func drawsGlass(_ type: String) throws -> Bool {
        try coreSources(declaring: type).contains {
            $0.contains("GlassPlate.make(")
                || $0.contains("SwitchPlateView(")
        }
    }

    /// The register is empty, so the needle proves itself on a Core
    /// view that draws glass and on one that only nests it.
    @Test("the glass needle tells a glass view from a plain one")
    func needleSeesGlass() throws {
        #expect(try Self.drawsGlass("DragMarkerView"))
        #expect(try !Self.drawsGlass("HostedShelfView"))
    }

    @Test("every hosted Core view that draws glass is registered")
    func glassHostsAreRegistered() throws {
        var hosted: Set<String> = []
        var anyHosted: Set<String> = []
        for file in try SourceScan.censusSources(
            under: Self.repo.appendingPathComponent("Sources/KiwiDesk")
        ) {
            let source = try SourceScan.strippedSource(at: file)
            guard source.contains("NSViewRepresentable") else { continue }
            for type in Self.hostedTypes(in: source) {
                anyHosted.insert(type)
                guard try Self.drawsGlass(type) else { continue }
                hosted.insert(type)
                #expect(
                    Self.glassHosts[type] != nil,
                    Comment(
                        rawValue:
                            "\(file.lastPathComponent) hosts \(type), "
                            + "which draws glass, outside the register"
                    )
                )
            }
        }
        #expect(
            Set(Self.glassHosts.keys).isSubset(of: hosted),
            "a register entry hosts nothing: \(Self.glassHosts.keys)"
        )
        #expect(
            Set(Self.nestedGlassHosts.keys).isSubset(of: anyHosted),
            "a nested entry is hosted nowhere: \(Self.nestedGlassHosts)"
        )
    }

    /// The reading itself: every representable in a file counts,
    /// and a class name matches as a whole word only.
    @Test("every makeNSView in a file is read, names as whole words")
    func readsEveryHost() {
        let two = """
            func makeNSView(context: Context) -> NSTextField { x }
            func makeNSView(context: Context) -> DragMarkerView { y }
            """
        #expect(
            Self.hostedTypes(in: two) == ["NSTextField", "DragMarkerView"]
        )
        #expect(
            Self.declares("DragMarker", in: "final class DragMarker: A {}")
        )
        #expect(
            !Self.declares("DragMarker", in: "final class DragMarkerView {}")
        )
    }
}
