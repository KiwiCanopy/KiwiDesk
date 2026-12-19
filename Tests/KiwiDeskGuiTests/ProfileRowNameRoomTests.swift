import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile row keeps its name beside both badges and the Make
/// Default menu (#4088). Two names of one length must draw two
/// pictures: where the name has no room, both draw the same one.
/// Main-actor spend: two small renders a locale and width.
@MainActor
@Suite("A profile row's name keeps its room (#4088)")
struct ProfileRowNameRoomTests {
    private func picture(
        _ name: String,
        locale: String,
        width: CGFloat
    ) throws -> Data {
        LocalizationManager.shared.select(locale)
        let model = makeTestModel(core: makeTestCore())
        func row(
            _ name: String,
            _ counts: Set<Int>,
            _ sets: [[String]]
        ) -> ProfileSummary {
            ProfileSummary(
                name: name,
                profileID: .legacy(name: name),
                counts: counts,
                sets: sets,
                isDormant: false,
                defaultCounts: counts,
                matchesLive: true,
                matchesConnectedCount: true,
                spaceCount: 6,
                shortcutOverrideCount: 0,
                isBuiltIn: false
            )
        }
        let summary = row(
            name,
            [1],
            [["Fixture A:2560x1440"], ["Built-in Retina Display:1728x1117"]]
        )
        model.profileSummaries = [summary, row("Dual", [2], [])]
        model.connectedScreenCount = 1
        model.activeProfile = name
        let view = NSHostingView(
            rootView: ProfilesSection(model: model).profileRow(summary)
                .frame(width: width)
        )
        view.frame = NSRect(x: 0, y: 0, width: width, height: 60)
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(
            view.bitmapImageRepForCachingDisplay(in: view.bounds)
        )
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return try #require(
            bitmap.representation(using: .png, properties: [:])
        )
    }

    @Test(
        "the name is drawn beside both badges",
        arguments: ["en", "de"],
        [CGFloat(924), 650]
    )
    func nameIsDrawn(locale: String, width: CGFloat) throws {
        let test = try picture("Test", locale: locale, width: width)
        #expect(test == (try picture("Test", locale: locale, width: width)))
        #expect(test != (try picture("Tent", locale: locale, width: width)))
    }
}
