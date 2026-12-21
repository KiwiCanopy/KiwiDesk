import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile is the default for a screen count, never for all of
/// them (#3648): a reader naming one count asks for that one
/// (#4091). Main-actor spend: a model and three small renders.
@MainActor
@Suite("A default is read for its own screen count (#4091)")
struct DefaultForCountTests {
    private func summary(
        _ name: String,
        defaultFor defaults: Set<Int>
    ) -> ProfileSummary {
        ProfileSummary(
            name: name,
            profileID: .legacy(name: name),
            counts: [1, 2],
            sets: [],
            defaultCounts: defaults,
            matchesLive: false,
            matchesConnectedCount: true,
            spaceCount: 0,
            shortcutOverrideCount: 0,
            isBuiltIn: false
        )
    }

    /// "A" comes first in the list whichever count is asked for, so
    /// an answer by order alone names it.
    @Test("a setup nobody holds binds the default for its count")
    func fallbackReadsTheCount() {
        let (card, model) = DesktopBindingFixture.makeCard()
        model.profiles.summaries = [
            summary("A", defaultFor: [1]), summary("B", defaultFor: [2]),
        ]
        #expect(card.fallbackProfile(1) == "A")
        #expect(card.fallbackProfile(2) == "B")
        model.profiles.summaries = [
            summary("A", defaultFor: [1]), summary("B", defaultFor: []),
        ]
        #expect(card.fallbackProfile(2) == "A")
        #expect(card.fallbackProfile(3) == nil)
    }

    private func chips(
        _ summaries: [ProfileSummary],
        in model: SettingsModel
    ) throws -> Data {
        model.profiles.summaries = summaries
        let preview = try #require(
            HomeCardPreview.preview(for: .profiles, model: model)
        )
        let view = NSHostingView(
            rootView: preview.frame(width: 200, height: 30)
        )
        view.frame = NSRect(x: 0, y: 0, width: 200, height: 30)
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(
            view.bitmapImageRepForCachingDisplay(in: view.bounds)
        )
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return try #require(
            bitmap.representation(using: .png, properties: [:])
        )
    }

    @Test("Home fills the connected count's default alone")
    func homeFillsOneName() throws {
        let model = makeTestModel(core: makeTestCore())
        model.profiles.connectedScreenCount = 1
        let wanted = try chips(
            [summary("A", defaultFor: [1]), summary("B", defaultFor: [])],
            in: model
        )
        let both = try chips(
            [summary("A", defaultFor: [1]), summary("B", defaultFor: [2])],
            in: model
        )
        let none = try chips(
            [summary("A", defaultFor: []), summary("B", defaultFor: [])],
            in: model
        )
        // The control: a fill does show in the picture.
        #expect(wanted != none)
        #expect(both == wanted)
    }
}
