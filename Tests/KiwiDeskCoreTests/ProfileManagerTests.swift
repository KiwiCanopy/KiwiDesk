import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeManager() -> ProfileManager {
    let root =
        testTemporaryDirectory
        .appendingPathComponent("kiwi-profiles-\(UUID().uuidString)")
    let manager = ProfileManager(
        directory: root.appendingPathComponent("profiles")
    )
    // This Mac's folder, which holds the per-count default (#3648).
    manager.machine = MachineConfigStore(
        directory: root.appendingPathComponent("machine")
    )
    return manager
}

private func makeProfile(
    name: String,
    monitors: [String],
    pins: [SpaceID: String] = [:],
    mains: [SpaceID] = [],
    modes: [SpaceID: LayoutMode] = ["1": .bsp]
) -> Profile {
    Profile(
        name: name,
        monitorSets: [MonitorSet(monitors: monitors)],
        spaceMonitorMap: ScreenOrder(monitors).storing(
            runtime: pins,
            over: ScreenPins()
        ),
        mainSpaces: mains,
        spaceModes: modes,
        settings: TilingSettings(),
        // Whole seconds: profile files store ISO-8601 dates,
        // which drop sub-second precision.
        savedAt: Date(timeIntervalSince1970: 1_780_000_000)
    )
}

@Suite("ProfileManager", .serialized)
@MainActor
struct ProfileManagerTests {
    @Test("Save, list, and read round-trip")
    func roundTrip() throws {
        let manager = makeManager()
        let profile = makeProfile(
            name: "Developer Rig",
            monitors: ["LG 27:2560x1440"],
            pins: [SpaceID("code"): "LG 27:2560x1440"],
            mains: [SpaceID("music")],
            modes: ["code": .bsp, "music": .floating]
        )
        try manager.save(profile)
        #expect(manager.list() == ["Developer Rig"])
        // `save` is the adopting write (profiles.md ▸ API shape).
        #expect(manager.currentName == "Developer Rig")
        #expect(!manager.isDirty)

        let loaded = try manager.read(name: "Developer Rig")
        #expect(loaded == profile)
    }

    /// `read` is the one load door since #1249 deleted `load`,
    /// and profiles.md ▸ API shape promises it touches no
    /// in-memory state — newly load-bearing, because a `read`
    /// that adopted would make every apply door's `becameLive`
    /// arrive too late to see the outgoing name.
    @Test("Reading a profile adopts nothing")
    func readDoesNotAdopt() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(name: "live", monitors: ["A:100x100"])
        )
        try manager.write(
            makeProfile(name: "other", monitors: ["B:200x200"])
        )
        manager.markDirty()

        _ = try manager.read(name: "other")
        #expect(manager.currentName == "live")
        #expect(manager.isDirty)
    }

    @Test("Exact set match wins over the count default")
    func matchPriority() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(
                name: "docked",
                monitors: ["LG 27:2560x1440"]
            )
        )
        try manager.save(
            makeProfile(
                name: "a-default",
                monitors: ["Dell 24:1920x1080"]
            )
        )
        try manager.setDefault(name: "a-default", count: 1)
        let match = manager.match(
            fingerprints: ["LG 27:2560x1440"]
        )
        guard case .exact(let profile) = match else {
            Issue.record("expected exact match, got \(match)")
            return
        }
        #expect(profile.name == "docked")
    }

    @Test("Unknown monitors fall back to the count default")
    func countDefaultFallback() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(
                name: "dual",
                monitors: ["A:1x1", "B:2x2"]
            )
        )
        // A save makes no default; only the deliberate act does.
        #expect(manager.match(fingerprints: ["C:3x3", "D:4x4"]) == .none)
        try manager.setDefault(name: "dual", count: 2)
        let match = manager.match(
            fingerprints: ["C:3x3", "D:4x4"]
        )
        guard case .countDefault(let profile) = match else {
            Issue.record("expected default, got \(match)")
            return
        }
        #expect(profile.name == "dual")
        // No profile of that count at all -> none.
        #expect(
            manager.match(fingerprints: ["C:3x3"]) == .none
        )
    }

    @Test("A save makes no default")
    func saveMakesNoDefault() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(name: "first", monitors: ["A:1x1"])
        )
        #expect(manager.defaultProfile(count: 1) == nil)
    }

    @Test("Deleting the default leaves its count with none")
    func deleteLeavesNoDefault() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(name: "alpha", monitors: ["A:1x1"])
        )
        try manager.save(
            makeProfile(name: "beta", monitors: ["B:2x2"])
        )
        try manager.setDefault(name: "alpha", count: 1)
        try manager.delete(name: "alpha")
        #expect(manager.list() == ["beta"])
        #expect(manager.defaultProfile(count: 1) == nil)
    }

    @Test("setDefault re-designates within the count")
    func setDefault() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(name: "alpha", monitors: ["A:1x1"])
        )
        try manager.save(
            makeProfile(name: "beta", monitors: ["B:2x2"])
        )
        try manager.setDefault(name: "beta", count: 1)
        #expect(
            manager.defaultProfile(count: 1)?.name == "beta"
        )
        try manager.setDefault(name: "alpha", count: 1)
        #expect(
            manager.defaultProfile(count: 1)?.name == "alpha"
        )
    }

    @Test("freeName suffixes to the next free number")
    func freeName() throws {
        let manager = makeManager()
        #expect(manager.freeName(base: "Developer") == "Developer")
        try manager.save(
            makeProfile(name: "Developer", monitors: ["A:1x1"])
        )
        #expect(
            manager.freeName(base: "Developer") == "Developer_1"
        )
        try manager.save(
            makeProfile(
                name: "Developer_1",
                monitors: ["A:1x1"]
            )
        )
        #expect(
            manager.freeName(base: "Developer") == "Developer_2"
        )
    }

    @Test("freeName collides case-insensitively (APFS)")
    func freeNameCaseInsensitive() throws {
        let manager = makeManager()
        try manager.save(
            makeProfile(name: "my setup", monitors: ["A:1x1"])
        )
        // "My Setup.json" would overwrite "my setup.json" on
        // a case-insensitive filesystem — the availability
        // rule must treat them as the same name.
        #expect(
            manager.freeName(base: "My Setup") == "My Setup_1"
        )
    }

    @Test("Invalid profile files are skipped, not fatal")
    func invalidSkipped() throws {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-profiles-\(UUID().uuidString)"
            )
        let manager = ProfileManager(directory: directory)
        try manager.save(
            makeProfile(name: "good", monitors: ["A:1x1"])
        )
        try "not json".write(
            to: directory.appendingPathComponent("bad.json"),
            atomically: true,
            encoding: .utf8
        )
        #expect(manager.list() == ["bad", "good"])
        #expect(manager.allProfiles().map(\.name) == ["good"])
        // The same file `allProfiles()` skips is the one the GUI
        // greys out and offers a Reveal and a Delete for (#246).
        #expect(manager.brokenProfiles().map(\.name) == ["bad"])
        // "not json" is not JSON, so the row may promise that
        // opening the file shows the damage (#678 Phase 4 pass 9).
        #expect(
            manager.brokenProfiles().map(\.cause) == [.malformedJSON]
        )
    }

    @Test("A broken profile's cause splits syntax from shape")
    func brokenCauseSplitsSyntaxFromShape() throws {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-profiles-\(UUID().uuidString)"
            )
        let manager = ProfileManager(directory: directory)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        // Valid JSON the decoder reaches into and rejects: an
        // object with none of the keys `Profile` requires. The
        // user cannot see anything wrong by opening it, which is
        // the whole reason the two causes read differently.
        try "{\"nope\": 1}".write(
            to: directory.appendingPathComponent("shape.json"),
            atomically: true,
            encoding: .utf8
        )
        // Not JSON at all — a lost brace, visible on sight.
        try "{".write(
            to: directory.appendingPathComponent("syntax.json"),
            atomically: true,
            encoding: .utf8
        )
        let causes = Dictionary(
            uniqueKeysWithValues: manager.brokenProfiles().map {
                ($0.name, $0.cause)
            }
        )
        #expect(causes["shape"] == .unexpectedShape)
        #expect(causes["syntax"] == .malformedJSON)
    }
}
