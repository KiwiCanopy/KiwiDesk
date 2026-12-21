import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// "Show me" asks the Mac's own Desktop reach, not whichever
/// Settings model was built last (#4155): What's new can draw
/// before Settings exists.
@MainActor
@Suite("Spotlight landing takes the reach")
struct SpotlightLandingReachTests {
    /// A spotlight id whose row only the bridge draws.
    private static let bridged = SettingKey.shortcuts(.desktopCue).id

    @Test("a bridge-gated row lands only where the bridge is up")
    func bridgeGatedRowFollowsTheReach() {
        LocalizationManager.shared.select("en")
        let up = SettingsSearchIndex.Reach(
            drive: true,
            move: true,
            switch: true
        )
        #expect(SpotlightLanding.anchor(for: Self.bridged, reach: up) != nil)
        #expect(
            SpotlightLanding.anchor(
                for: Self.bridged,
                reach: .noDesktops
            ) == nil
        )
    }

    /// The row draws "Show me" from the same landing the trail
    /// takes, so a row lands where its link says it does.
    @Test("a row links only where its setting lands")
    func linkFollowsTheLanding() {
        let entry = UpdateNotesDigest.SpotlightEntry(
            row: ReleaseNotes.SpotlightRow(
                title: "Row",
                line: "L.",
                setting: Self.bridged
            ),
            version: "9999.2.0"
        )
        var shown = 0
        let lands = SpotlightShowMe(
            landing: { _ in SettingsAnchor(destination: .looks) },
            show: { _ in shown += 1 }
        )
        let drops = SpotlightShowMe(
            landing: { _ in nil },
            show: { _ in shown += 1 }
        )
        #expect(drops.link(for: entry) == nil)
        lands.link(for: entry)?()
        #expect(shown == 1)
    }

    @Test("an unwired coordinator lands nowhere")
    func unwiredLandsNowhere() throws {
        let coordinator = WhatsNewCoordinator(
            record: WhatsNewRecord(makeScratchDefaults().defaults),
            host: try FeedFixture.host(version: "9999.1.0"),
            feedURL: { nil }
        )
        #expect(coordinator.landing(Self.bridged) == nil)
    }
}
