import Foundation
import Testing

@testable import KiwiDeskCore

private func makeProfile(monitors: [String]) -> Profile {
    Profile(
        name: "p",
        monitorSets: [MonitorSet(monitors: monitors)],
        spaceModes: ["1": .bsp],
        settings: TilingSettings(),
        // Whole seconds: profile files store ISO-8601 dates.
        savedAt: Date(timeIntervalSince1970: 1_780_000_000)
    )
}

/// The dormant profile's file shape (#1530): no monitor set
/// beside its `screen_counts` (#3644), amending #36's "zero sets is
/// invalid".
/// Split from `ProfileModelTests` at the §2.1 target.
@Suite("Dormant profile file shape (#1530)")
struct DormantProfileModelTests {
    /// #1530 amends #36: zero sets is valid when the count rides
    /// along — a dormant profile.
    @Test("A dormant profile decodes from its screen_counts")
    func dormantDecodes() throws {
        let json = """
            {"id": "T", "name": "resting", "monitor_sets": [],
             "screen_counts": [2],
             "space_modes": {}, "settings": {},
             "saved_at": "2026-06-01T00:00:00Z"}
            """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let profile = try decoder.decode(
            Profile.self,
            from: Data(json.utf8)
        )
        #expect(profile.isDormant)
        #expect(profile.screenCounts == [2])
    }

    @Test("A zero screen count does not make a dormant profile")
    func zeroCountRefused() {
        let json = """
            {"id": "T", "name": "broken", "monitor_sets": [],
             "screen_counts": [0],
             "space_modes": {}, "settings": {},
             "saved_at": "2026-06-01T00:00:00Z"}
            """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(throws: DecodingError.self) {
            try decoder.decode(
                Profile.self,
                from: Data(json.utf8)
            )
        }
    }

    @Test("Release keeps the count; upsert wakes it at that count")
    func releaseAndWake() throws {
        var profile = makeProfile(monitors: ["A:1x1", "B:2x2"])
        let missing = profile.release(["C:3x3", "D:4x4"])
        #expect(!missing)
        let released = profile.release(["B:2x2", "A:1x1"])
        #expect(released)
        #expect(profile.isDormant)
        #expect(profile.screenCounts == [2])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let back = try decoder.decode(
            Profile.self,
            from: encoder.encode(profile)
        )
        #expect(back == profile)
        // A set of another count joins and leaves 2 dormant (#3644).
        profile.upsert(MonitorSet(monitors: ["C:3x3"]))
        #expect(!profile.isDormant)
        #expect(profile.screenCounts == [1, 2])
        let other = try #require(
            String(data: encoder.encode(profile), encoding: .utf8)
        )
        #expect(other.contains("screen_counts"))
        profile.upsert(MonitorSet(monitors: ["C:3x3", "D:4x4"]))
        #expect(profile.knows(count: 2))
        // A profile holding a set of every count it knows writes no
        // `screen_counts`: the sets state them.
        let json = try #require(
            String(data: encoder.encode(profile), encoding: .utf8)
        )
        #expect(!json.contains("screen_counts"))
    }

    /// A profile built while no screen was known (#3644): its one
    /// count is 0, as `monitorCount` 0 was, so every reader of the
    /// count set — `knows`, the filing count, the binding overlap —
    /// answers for zero screens alike.
    @Test("A profile that knows no screen knows count 0")
    func zeroCountProfile() {
        let profile = Profile(
            name: "bare",
            monitorSets: [],
            spaceModes: [:],
            settings: TilingSettings()
        )
        #expect(profile.screenCounts == [0])
        #expect(profile.knows(count: 0))
        #expect(!profile.knows(count: 1))
        #expect(profile.filingCount(connected: 0) == 0)
        #expect(profile.filingCount(connected: 2) == 0)
        #expect(profile.sets(count: 0).isEmpty)
        #expect(Profile.spelled(profile.screenCounts) == "0")
        #expect(DesktopBinding.overlap([0], profile.screenCounts))
        #expect(!DesktopBinding.overlap([1], profile.screenCounts))
        let dual = Profile(
            name: "dual",
            monitorSets: [MonitorSet(monitors: ["A:1x1", "B:1x1"])],
            spaceModes: [:],
            settings: TilingSettings()
        )
        #expect(dual.screenCounts == [2])
        #expect(!dual.knows(count: 0))
    }
}
