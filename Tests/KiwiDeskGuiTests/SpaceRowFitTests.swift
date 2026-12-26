import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Space row and a lineup row fit the 600 pt goal's column in
/// every catalog (#4152 ▸ lane 8): the chips go under the name, then
/// the layout menu shrinks, then the name.
///
/// Main-actor spend: the page mounted once per catalog and settled by
/// a short run-loop spin; the rest is measured as text.
@Suite("Spaces rows fit the goal's column (#4152)", .serialized)
@MainActor
struct SpaceRowFitTests {
    private static var column: CGFloat {
        SettingsShellWidth.goalColumn - LegacyScrollerGutter.width
    }
    private static var interior: CGFloat {
        column - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }
    private static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    @Test("the chips give way first, then the menu, then the name")
    func theOrder() {
        let fit = SpaceRowFit(chips: 100, menu: 120)
        let whole = SpaceRowColumns()
        #expect(fit.columns(in: nil) == whole)
        let bare =
            2 * SpaceRowFit.inset + SpaceRowFit.nameInset
            + SpaceRowFit.trailing + whole.name + whole.menu
        #expect(fit.columns(in: bare + 100) == whole)
        #expect(
            fit.columns(in: bare + 99)
                == SpaceRowColumns(chipsBelow: true)
        )
        #expect(
            fit.columns(in: bare - 10)
                == SpaceRowColumns(chipsBelow: true, menu: 140)
        )
        #expect(
            fit.columns(in: bare - 50)
                == SpaceRowColumns(chipsBelow: true, name: 160, menu: 120)
        )
        #expect(
            fit.columns(in: 0)
                == SpaceRowColumns(
                    chipsBelow: true,
                    name: SpaceRowFit.nameFloor,
                    menu: 120
                )
        )
    }

    /// Short of a drawn part, the columns would run past the row.
    @Test("the counted parts cover the drawn ones")
    func partsAsCounted() {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let model = Self.model()
        func ideal(_ view: some View) -> CGFloat {
            NSHostingController(
                rootView: view.fixedSize()
                    .environmentObject(LocalizationManager.shared)
            )
            .sizeThatFits(in: CGSize(width: 2000, height: 400)).width
        }
        let icon = ideal(IconPicker(icon: .constant(""), preview: .chip))
        let long = String(repeating: "Held ", count: 40)
        let cut = ideal(BadgeChip(label: long, maxWidth: 180))
        #expect(
            SpaceRowFit(chips: [[long]], cap: 180).chips
                == 180 + SpaceRowFit.chipChrome + SpaceRowFit.gap
        )
        #expect(cut <= 180 + SpaceRowFit.chipChrome, "\(cut)")
        #expect(icon > 30 && icon <= SpaceRowFit.icon, "\(icon)")
        #expect(SpaceRowFit.icon - icon < 6, "\(icon)")
        let section = SpacesSection(model: model)
        let trailing =
            ideal(section.customizeButton("1"))
            + ideal(section.deleteButton("1"))
            + ideal(Divider().frame(height: 16).padding(.horizontal, 2))
            + 4 * SpaceRowFit.gap
        #expect(trailing <= SpaceRowFit.trailing, "\(trailing)")
        #expect(SpaceRowFit.trailing - trailing < 8, "\(trailing)")
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            let menu = SpaceRowFit(chips: []).menu
            let drawn = ideal(
                Picker("", selection: .constant(LayoutMode.bsp)) {
                    ForEach(LayoutMode.allCases, id: \.self) { mode in
                        Label(mode.displayName, systemImage: mode.symbol)
                            .tag(mode)
                    }
                }
                .labelsHidden().pickerStyle(.menu).controlSize(.large)
            )
            #expect(drawn > 60 && drawn <= menu, "\(code): \(drawn)")
            #expect(menu - drawn < 12, "\(code): \(drawn) in \(menu)")
            for labels in [["Fallback"], ["Fallback", "Studio Display"]] {
                let run = ideal(
                    HStack(spacing: SpaceRowFit.gap) {
                        ForEach(labels, id: \.self) { BadgeChip(label: $0) }
                    }
                )
                let counted =
                    SpaceRowFit(chips: [labels]).chips - SpaceRowFit.gap
                #expect(run <= counted && counted - run < 4, "\(run)")
            }
        }
    }

    @Test("the page fits with every chip and a full lineup drawn")
    func pageFits() {
        defer { LocalizationManager.shared.select("en") }
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            let model = Self.model()
            let size = Self.size(model)
            #expect(size.height > 500, "\(code) drew nothing")
            #expect(size.width <= Self.column, "\(code): \(size.width)")
            let columns = SpaceRowFit(
                chips: model.config.spaces.map(
                    SpacesSection(model: model).chipLabels
                )
            )
            .columns(in: Self.interior)
            #expect(columns.chipsBelow, "\(code): the chips stay")
            #expect(columns.name > SpaceRowFit.nameFloor, "\(code)")
        }
    }

    /// The page's drawn content once its card has read the column: a
    /// row too wide for the page widens the scroll view's document.
    private static func size(_ model: SettingsModel) -> CGSize {
        let host = NSHostingController(
            rootView: SpacesSection(model: model)
                .frame(width: column, height: 900)
                .environmentObject(LocalizationManager.shared)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        for _ in 0..<5 {
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        return document(in: host.view)?.frame.size ?? .zero
    }

    private static func document(in view: NSView) -> NSView? {
        if let scroll = view as? NSScrollView { return scroll.documentView }
        return view.subviews.lazy.compactMap(document(in:)).first
    }

    private static func model() -> SettingsModel {
        let model = LineupFixture.model([
            LineupFixture.lineup(
                "Work",
                [LineupFixture.left: "1", LineupFixture.right: "3"],
                focus: LineupFixture.right
            ),
            LineupFixture.lineup("Mail"),
        ])
        model.config.fallbackSpace = "1"
        return model
    }
}
