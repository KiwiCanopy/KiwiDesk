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
    /// The title's row from the header's top: its 16 pt padding
    /// and the 22 pt title's line, above the summary.
    private static let titleRows: CGFloat = 44
    /// A name the widest column shows whole beside the title.
    private static let medium = "Test mit langem Namen"
    /// The narrowest page column (#4152).
    private static let leastColumn = SettingsShellWidth.narrowestColumn

    private func header(
        _ name: String,
        page: SettingsDestination,
        width: CGFloat
    ) -> some View {
        let model = makeTestModel(core: makeTestCore())
        model.show(.advanced, arrival: .still)
        model.navigate(to: page)
        model.activeProfile = name
        return SettingsHeaderBar(model: model, root: .advanced)
    }

    @Test(
        "the window's least width holds the header",
        arguments: ["en", "de", "ru", "fr"],
        [SettingsDestination.spaces, .profiles, .gapsAndBorders]
    )
    func fits(locale: String, page: SettingsDestination) {
        LocalizationManager.shared.select(locale)
        defer { LocalizationManager.shared.select("en") }
        let width = Self.leastColumn
        // The header fills the width it is offered, and answers more
        // only where its controls need more.
        let drawn = NSHostingController(
            rootView: header(Self.long, page: page, width: width)
        )
        .sizeThatFits(in: CGSize(width: width, height: 400)).width
        #expect(drawn == width)
    }

    /// The header's first `shown` points, all of it by default, and
    /// its top `rows` points, all of it by default.
    private func picture(
        _ name: String,
        on page: SettingsDestination = .profiles,
        width: CGFloat,
        shown: CGFloat? = nil,
        rows: CGFloat? = nil
    ) throws -> Data {
        // Held to the top: the host centres a shorter header lower.
        let view = NSHostingView(
            rootView: header(name, page: page, width: width)
                .frame(maxHeight: .infinity, alignment: .top)
        )
        view.frame = NSRect(x: 0, y: 0, width: width, height: 120)
        view.layoutSubtreeIfNeeded()
        var area = view.bounds
        area.size.width = shown ?? width
        if let rows { area.size.height = rows }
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
        let wide = SettingsTheme.contentMaxWidth
        #expect(
            try picture(Self.medium + "m", width: wide)
                != picture(Self.medium + "i", width: wide)
        )
        // Under the summary the chip has the column; a name past
        // it still gives way.
        let narrow = Self.leastColumn
        let longer = Self.long + " " + Self.long
        #expect(
            try picture(longer + "m", width: narrow)
                == picture(longer + "i", width: narrow)
        )
    }

    /// The title ends before `end`; the chip after it gives way to
    /// it, never the other way round. Only the title's row is
    /// compared, against a short name at the widest column where the
    /// full-size title is drawn: the summary wraps and the chip drops
    /// before the title steps down (#4152).
    @Test(
        "the title keeps its room beside a long name",
        arguments: zip(
            [SettingsDestination.spaces, .gapsAndBorders],
            [CGFloat(120), 200]
        )
    )
    func titleStaysWhole(
        page: SettingsDestination,
        end: CGFloat
    ) throws {
        LocalizationManager.shared.select("en")
        let width = Self.leastColumn
        let long = try picture(
            Self.long,
            on: page,
            width: width,
            shown: end,
            rows: Self.titleRows
        )
        let short = try picture(
            "Desk",
            on: page,
            width: SettingsTheme.contentMaxWidth,
            shown: end,
            rows: Self.titleRows
        )
        #expect(long == short)
    }

    /// Beside the chip the summary keeps `summaryFloor`, under the title
    /// the whole row, and either shows every word in its two lines.
    @Test("no page's summary is cut, in any catalog")
    func summariesShowWhole() throws {
        defer { LocalizationManager.shared.select("en") }
        let models = try EveryPageFitsTests.models()
        func height(_ text: String, _ width: CGFloat) -> CGFloat {
            NSHostingController(rootView: Text(text).font(.callout))
                .sizeThatFits(in: CGSize(width: width, height: 400)).height
        }
        let twoLines = height("a\nb", 400)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for page in SettingsDestination.allCases {
                let model = try #require(models[page])
                let text = HomeCardContent.subtitle(for: page, model: model)
                #expect(!text.isEmpty, "\(code) \(page)")
                let row =
                    Self.leastColumn - 2 * SettingsHeaderBar.gutter - 24
                    - PageFit.natural(SettingsRootSwitch(model: model))
                #expect(height(text, row) <= twoLines, "\(code): \(text)")
                guard page.showsProfileContext else { continue }
                #expect(
                    height(text, SettingsHeaderBar.summaryFloor)
                        <= twoLines,
                    "\(code): \(text)"
                )
            }
        }
    }

    /// Where a long name fits beside the title only once capped, the
    /// chip keeps the title's row: the header is no taller than with
    /// a short name (#4152 ▸ 2b, the ladder's capped rung).
    @Test("a capped name keeps the chip beside the title")
    func cappedNameStaysInline() {
        LocalizationManager.shared.select("en")
        let width = SettingsTheme.contentMaxWidth
        func height(_ name: String) -> CGFloat {
            NSHostingController(
                rootView: header(name, page: .spaces, width: width)
            )
            .sizeThatFits(in: CGSize(width: width, height: 400)).height
        }
        let longer = Self.long + " " + Self.long
        #expect(height(longer) == height("Desk"))
    }
}
