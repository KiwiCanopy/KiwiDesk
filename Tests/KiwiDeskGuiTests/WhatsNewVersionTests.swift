import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// `open_whats_new [version]` (#4185): the coordinator's
/// `browse(at:)` keeps the support strip's rank — an update offer, then owed
/// notes — and judges a named release against the cached feed
/// alone, through the release menu's own list.
@MainActor
@Suite("What's New on a named release (#4185)", .serialized)
struct WhatsNewVersionTests {
    private final class Log {
        var shown: [WhatsNewWindowController] = []
    }

    private static func coordinator(
        current: String = "9999.2.0",
        feed: [WhatsNewFeed.Item]?
    ) throws -> (WhatsNewCoordinator, WhatsNewRecord, Log) {
        let (coordinator, record, _) = try WhatsNewFixture.coordinator(
            current: current,
            lastRun: "9999.1.0",
            feed: feed
        )
        let log = Log()
        coordinator.presents = { log.shown.append($0) }
        return (coordinator, record, log)
    }

    @Test("A cached release opens on itself, matched as Sparkle compares")
    func opensOnTheRelease() async throws {
        let (coordinator, record, log) = try Self.coordinator(feed: nil)
        record.cacheFeed(WhatsNewFixture.items(["9999.2.0", "9999.1.0"]))
        let answer = coordinator.browse(at: "9999.1")
        #expect(answer == .opened(.release))
        let shown = try #require(log.shown.first)
        #expect(shown.menu?.opening == .release("9999.1.0"))
        await coordinator.browseFetch?.value
        #expect(log.shown.count == 1)
    }

    @Test("A release the menu does not list is refused, opening nothing")
    func unknownIsRefused() throws {
        let (coordinator, record, log) = try Self.coordinator(feed: nil)
        record.cacheFeed(
            WhatsNewFixture.items(["9999.3.0", "9999.2.0", "9999.1.0"])
        )
        // Cached but newer than the running version: the picker
        // omits it, so the name is refused.
        #expect(coordinator.browse(at: "9999.3.0") == .unknownVersion)
        #expect(coordinator.browse(at: "9998.0.0") == .unknownVersion)
        #expect(log.shown.isEmpty)
        #expect(coordinator.window == nil)
    }

    @Test("Nothing cached refuses, and the read for a retry starts")
    func nothingCachedWarms() async throws {
        let (coordinator, record, log) = try Self.coordinator(
            feed: WhatsNewFixture.items(["9999.2.0", "9999.1.0"])
        )
        #expect(coordinator.browse(at: "9999.1.0") == .notesNotLoaded)
        let read = try #require(coordinator.browseFetch)
        await read.value
        #expect(log.shown.isEmpty)
        #expect(record.cachedFeed.count == 2)
        #expect(coordinator.browse(at: "9999.1.0") == .opened(.release))
    }

    @Test("A named call leaves a strip click's read to open its window")
    func stripReadSurvives() async throws {
        let (coordinator, _, log) = try Self.coordinator(
            feed: WhatsNewFixture.items(["9999.2.0", "9999.1.0"])
        )
        coordinator.browse()
        let homeRead = try #require(coordinator.browseFetch)
        #expect(coordinator.browse(at: "9999.1.0") == .notesNotLoaded)
        #expect(coordinator.browseFetch == homeRead)
        await homeRead.value
        #expect(log.shown.count == 1)
    }

    @Test("A named release replaces the browsing window on another")
    func replacesBrowsing() async throws {
        let (coordinator, record, log) = try Self.coordinator(feed: nil)
        record.cacheFeed(WhatsNewFixture.items(["9999.2.0", "9999.1.0"]))
        coordinator.browse()
        let home = try #require(log.shown.first)
        _ = coordinator.browse(at: "9999.1.0")
        let named = try #require(coordinator.window)
        #expect(named !== home)
        #expect(named.menu?.opening == .release("9999.1.0"))
        await coordinator.browseFetch?.value
    }

    @Test("Owed notes and an update offer outrank the release")
    func rankHolds() async throws {
        let (coordinator, _, log) = try Self.coordinator(
            current: "9999.3.0",
            feed: WhatsNewFixture.items(["9999.3.0", "9999.2.0", "9999.1.0"])
        )
        await coordinator.launched(opensWindow: false, existingUser: true)
        #expect(coordinator.browse(at: "9999.1.0") == .opened(.owedNotes))
        #expect(log.shown.first?.menu?.opening == .since("9999.1.0"))
        coordinator.frontsUpdateOffer = { true }
        #expect(coordinator.browse(at: "9999.1.0") == .opened(.updateOffer))
        #expect(log.shown.count == 1)
    }
}
