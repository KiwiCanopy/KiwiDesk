import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The looks step fits the tour's fixed window in every catalog, with
/// the wallpaper row's warning (#4115) or the Settings draft caption.
/// Reached from Spaces, so Back is drawn, and laid out in a window:
/// the strips take their scroller room only once they know their
/// width, which a bare `fittingSize` never tells them.
///
/// Spends: two window layouts per catalog on the main actor.
@Suite("The looks page fits the tour window (#4115)")
@MainActor
struct OnboardingLooksFitTests {
    private static let budget =
        OnboardingView.size.height - 2 * OnboardingView.inset.height
        - OnboardingProgressRow.pipHeight - OnboardingView.spacing
    private static let width =
        OnboardingView.size.width - 2 * OnboardingView.inset.width

    private func model(draft: Bool) throws -> OnboardingModel {
        let model = OnboardingModel()
        let looks = LookCatalog.bundled(sizes: [])
        var live = TilingSettings()
        try #require(looks.first).apply(to: &live)
        let settings = live
        model.tilingSettings = { settings }
        model.shelfLooks = { looks }
        model.shelfPalettes = { PaletteCatalog.bundled() }
        model.settingsDraftPending = { draft }
        model.beginPresentation(at: .spaces)
        model.continueAfterSpaces()
        try #require(model.step == .looks && model.back != nil)
        return model
    }

    /// The page's height before and after the window laid it out.
    private func heights(_ page: some View) -> (CGFloat, CGFloat) {
        let host = NSHostingView(
            rootView: page.frame(width: Self.width)
                .environmentObject(LocalizationManager.shared)
        )
        let bare = host.fittingSize.height
        let window = NSWindow(
            contentRect: CGRect(
                x: 0,
                y: 0,
                width: Self.width,
                height: Self.budget
            ),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        // Never by spinning the run loop: another suite's task would
        // run under this test's language.
        for _ in 0..<3 {
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
        return (bare, host.fittingSize.height)
    }

    @Test("the looks page fits in every catalog", arguments: [false, true])
    func looksFit(draft: Bool) throws {
        defer { LocalizationManager.shared.select("en") }
        let locales = ["en"] + LocalizationManager.shared.available
        #expect(locales.count > 5, "too few catalogs measured")
        var tallest: (height: CGFloat, at: String) = (0, "")
        let style = NSScroller.preferredScrollerStyle
        for locale in locales {
            LocalizationManager.shared.select(locale)
            let page = OnboardingLooksStep(model: try model(draft: draft))
            let (bare, height) = heights(page)
            // A disabled strip draws no legacy scroller, so a blocked
            // page takes no room where a mouse sets that style (#4115).
            #expect(
                height > bare || (draft && style == .legacy),
                "\(locale): the strips took no room"
            )
            #expect(height <= Self.budget, "\(locale): \(height)")
            if height > tallest.height { tallest = (height, locale) }
        }
        // The slack a longer caption is written against (#2877).
        print(
            "OnboardingLooksFitTests: draft \(draft), tallest "
                + "\(tallest.at) \(tallest.height) of \(Self.budget), "
                + "scroller style \(style.rawValue)"
        )
    }
}
