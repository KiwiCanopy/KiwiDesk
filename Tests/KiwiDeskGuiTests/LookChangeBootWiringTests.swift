import Foundation
import Testing

/// The boot holds `look_change` until its scan ends, so the boot tail
/// owes the settle (#3924). The tail is not test-drivable, so the call
/// is needled where it runs: after `.ready` lifts the hold. The
/// layouts' settle is held the same way (#3989).
@Suite("Boot announces the look (#3924)")
struct LookChangeBootWiringTests {
    @Test("finishBoot schedules the settle once ready")
    func bootSchedulesTheSettle() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
                )
        ).split(whereSeparator: \.isWhitespace).joined()
        let boot = try #require(
            source.range(of: "privatefuncfinishBoot(){")
        )
        #expect(
            source[boot.upperBound...].contains(
                "boot.publish(.ready)scheduleLookSettle()}"
            )
        )
        #expect(
            source[boot.upperBound...].contains(
                "boot.reachedReady=truesettleLayouts()"
            )
        )
    }
}
