import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A long profile name shortens in the header and never sets the
/// page's width (#4094). Main-actor spend: a model and up to four
/// hosted headers a case.
@MainActor
@Suite("The header fits a long profile name (#4094)", .serialized)
struct HeaderProfileNameFitTests {
    private static let long = "Test mit einem ziemlich langen Profilnamen"

    private func header(
        _ name: String,
        page: SettingsDestination?,
        width: CGFloat
    ) -> some View {
        let model = makeTestModel(core: makeTestCore())
        model.settingsRoot = .advanced
        model.destination = page
        model.activeProfile = name
        return SettingsHeaderBar(model: model)
            .environment(
                \.settingsWidth,
                SettingsWidthClass.of(width: width)
            )
    }

    @Test(
        "the window's least width holds the header",
        arguments: ["en", "de", "ru", "fr"],
        [SettingsDestination?.none, .profiles, .gapsAndBorders]
    )
    func fits(locale: String, page: SettingsDestination?) {
        LocalizationManager.shared.select(locale)
        defer { LocalizationManager.shared.select("en") }
        let width = SettingsWidthClass.minimum
        // The header fills the width it is offered, and answers more
        // only where its controls need more.
        let drawn = NSHostingController(
            rootView: header(Self.long, page: page, width: width)
        )
        .sizeThatFits(in: CGSize(width: width, height: 400)).width
        #expect(drawn == width)
    }

    /// The header's first `shown` points, all of it by default.
    private func picture(
        _ name: String,
        on page: SettingsDestination? = .profiles,
        width: CGFloat,
        shown: CGFloat? = nil
    ) throws -> Data {
        let view = NSHostingView(
            rootView: header(name, page: page, width: width)
        )
        view.frame = NSRect(x: 0, y: 0, width: width, height: 120)
        view.layoutSubtreeIfNeeded()
        var area = view.bounds
        area.size.width = shown ?? width
        let bitmap = try #require(
            view.bitmapImageRepForCachingDisplay(in: area)
        )
        view.cacheDisplay(in: area, to: bitmap)
        return try #require(
            bitmap.representation(using: .png, properties: [:])
        )
    }

    /// Two names alike but for the last letter draw two pictures
    /// where the whole name shows, and one where its tail is cut.
    @Test("the name gives way only where the room ends")
    func roomyShowsTheWholeName() throws {
        LocalizationManager.shared.select("en")
        // Room for the name only where the search field gives first.
        let wide = SettingsWidthClass.rowBreakpoint + 80
        #expect(
            try picture(Self.long + "m", width: wide)
                != picture(Self.long + "i", width: wide)
        )
        let narrow = SettingsWidthClass.minimum
        #expect(
            try picture(Self.long + "m", width: narrow)
                == picture(Self.long + "i", width: narrow)
        )
    }

    /// The title ends before `end`; the search button after it moves
    /// with the name.
    @Test(
        "the title keeps its room beside a long name",
        arguments: zip(
            [SettingsDestination?.none, .profiles],
            [CGFloat(200), 230]
        )
    )
    func titleStaysWhole(
        page: SettingsDestination?,
        end: CGFloat
    ) throws {
        LocalizationManager.shared.select("en")
        let width = SettingsWidthClass.minimum
        let long = try picture(Self.long, on: page, width: width, shown: end)
        let short = try picture("Desk", on: page, width: width, shown: end)
        #expect(long == short)
    }
}
