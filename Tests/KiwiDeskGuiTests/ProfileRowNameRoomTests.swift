import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile row keeps its name beside its badges and the
/// Load button (#4088). Two names of one length must draw two
/// pictures: where the name has no room, both draw the same one.
/// How the title breaks is `ProfileTitleLayoutTests`'. Main-actor
/// spend: one or two models and up to three small renders a case.
@MainActor
@Suite("A profile row's name keeps its room (#4088)")
struct ProfileRowNameRoomTests {
    private static let insets =
        2
        * (SettingsMetrics.focusRingInset + SettingsMetrics.paneInset
            + SettingsMetrics.sectionPlateInset)

    /// The row at the window's minimum width, less an always-shown
    /// scroll bar, and at the content column's maximum.
    nonisolated enum RowWidth: CaseIterable {
        case narrowest, widest
    }

    private func points(_ width: RowWidth) -> CGFloat {
        switch width {
        case .narrowest:
            SettingsShellWidth.narrowestColumn - Self.insets - 16
        case .widest: SettingsTheme.contentMaxWidth - Self.insets
        }
    }

    private func row(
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

    /// The row of a profile with two screen setups, hosted.
    private func hosted(
        _ name: String,
        in model: SettingsModel,
        badged: Bool = true,
        ownLook: Bool = false,
        width: CGFloat
    ) -> NSView {
        let summary = row(
            name,
            badged ? [1] : [],
            [["Fixture A:2560x1440"], ["Built-in Retina Display:1728x1117"]]
        )
        model.profiles.summaries = [summary, row("Dual", [2], [])]
        model.profiles.connectedScreenCount = 1
        model.activeProfile = badged ? name : "Dual"
        model.guiManaged = true
        model.lookReachStored = ownLook ? [name: false] : [:]
        return NSHostingView(
            rootView: ProfilesSection(model: model).profileRow(summary)
                .frame(width: width)
        )
    }

    private func picture(_ view: NSView, width: CGFloat) throws -> Data {
        // The row's own height: a shorter picture cuts the name, which
        // leads the row, off its top.
        let height = view.fittingSize.height.rounded(.up)
        #expect(height > 20)
        view.frame = NSRect(x: 0, y: 0, width: width, height: height)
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
        "the name is drawn, whatever badges stand beside it",
        arguments: ["en", "de", "ru"].flatMap { locale in
            RowWidth.allCases.map { (locale, $0) }
        },
        [false, true]
    )
    func nameIsDrawn(_ at: (String, RowWidth), ownLook: Bool) throws {
        LocalizationManager.shared.select(at.0)
        defer { LocalizationManager.shared.select("en") }
        let model = makeTestModel(core: makeTestCore())
        func draw(_ name: String) throws -> Data {
            let width = points(at.1)
            return try picture(
                hosted(name, in: model, ownLook: ownLook, width: width),
                width: width
            )
        }
        let test = try draw("Test")
        let again = try draw("Test")
        let tent = try draw("Tent")
        #expect(test == again)
        #expect(test != tent)
    }

    private func height(
        _ name: String,
        locale: String,
        badged: Bool,
        ownLook: Bool = false,
        at width: RowWidth
    ) -> CGFloat {
        LocalizationManager.shared.select(locale)
        defer { LocalizationManager.shared.select("en") }
        return hosted(
            name,
            in: makeTestModel(core: makeTestCore()),
            badged: badged,
            ownLook: ownLook,
            width: points(width)
        )
        .fittingSize.height
    }

    /// Two badges leave the title narrower than the setup chips,
    /// which is where the row would offer it too little. In English
    /// they share the name's line at the widest column; a longer
    /// locale's drop under the name as at the narrowest (#4152),
    /// which `narrowDropsTheBadges` holds.
    @Test(
        "at full width the badges share the name's line in English",
        arguments: ["en"],
        [false, true]
    )
    func fullWidthIsOneLine(locale: String, ownLook: Bool) {
        let bare = height("Test", locale: locale, badged: false, at: .widest)
        #expect(bare > 0)
        let badged = height(
            "Test",
            locale: locale,
            badged: true,
            ownLook: ownLook,
            at: .widest
        )
        #expect(badged == bare)
    }

    @Test("badges with no room take a line of their own")
    func narrowDropsTheBadges() {
        let bare = height("Test", locale: "ru", badged: false, at: .narrowest)
        let badged = height(
            "Test",
            locale: "ru",
            badged: true,
            ownLook: true,
            at: .narrowest
        )
        #expect(badged > bare + 10)
    }
}
