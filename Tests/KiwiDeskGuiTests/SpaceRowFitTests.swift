import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Space row and a lineup row fit the narrowest column in
/// every catalog (#4152 ▸ lane 8).
///
/// Main-actor spend: the page mounted once per catalog and settled by
/// a short run-loop spin; the rest is measured as text.
@Suite("Spaces rows fit the narrowest column (#4152)", .serialized)
@MainActor
struct SpaceRowFitTests {
    private static var column: CGFloat {
        SettingsShellWidth.narrowestColumn - LegacyScrollerGutter.width
    }
    static var interior: CGFloat {
        column - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }
    static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    @Test("chips, menu, icon, then the name give way")
    func theOrder() {
        let fit = SpaceRowFit(chips: 100, menu: 120)
        let whole = SpaceRowColumns()
        #expect(fit.columns(in: nil) == whole)
        let bare =
            2 * SpaceRowFit.inset + whole.nameInset
            + SpaceRowFit.trailing + whole.name + whole.menu
        #expect(fit.columns(in: bare + 100) == whole)
        #expect(
            fit.columns(in: bare + 99)
                == SpaceRowColumns(chipsBelow: true)
        )
        #expect(
            fit.columns(in: bare - 30)
                == SpaceRowColumns(chipsBelow: true, menu: 120)
        )
        // The name is whole again for what the icon gave.
        #expect(
            fit.columns(in: bare - 31)
                == SpaceRowColumns(
                    chipsBelow: true,
                    compactIcon: true,
                    menu: 120
                )
        )
        #expect(
            fit.columns(in: bare - 40 - SpaceRowFit.compactSaves)
                == SpaceRowColumns(
                    chipsBelow: true,
                    compactIcon: true,
                    name: 170,
                    menu: 120
                )
        )
        #expect(fit.columns(in: 0).name == SpaceRowFit.nameFloor)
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
        #expect(icon > 30 && icon <= SpaceRowFit.icon, "\(icon)")
        #expect(SpaceRowFit.icon - icon < 6, "\(icon)")
        let compact = ideal(
            IconPicker(icon: .constant(""), preview: .chip, compact: true)
        )
        #expect(compact == IconPicker.compactSide, "\(compact)")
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

    @Test("the page fits with every chip, a lineup and a Space open")
    func pageFits() {
        defer { LocalizationManager.shared.select("en") }
        for code in Self.codes {
            // The fixture picks English.
            let model = Self.model()
            model.nav.openSpace = "1"
            LocalizationManager.shared.select(code)
            let size = Self.size(model)
            #expect(size.height > 900, "\(code) drew nothing")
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

    /// The page's rows shrink their way back from a width read too
    /// wide, so `pageFits` cannot see this; fixed content can.
    @Test("content too wide for the page leaves the reading alone")
    func pageWidthIsThePages() {
        var read: CGFloat?
        let width = Binding(get: { read }, set: { read = $0 })
        let host = NSHostingController(
            rootView: ScrollView { Color.clear.frame(width: 600, height: 9) }
                .scrollPageWidth(width)
                .frame(width: 508, height: 400)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        Self.settle(host.view)
        #expect(read == 508)
    }

    /// Read inside the scroll view, the rows still settle on the
    /// page's width pass by pass, so only the source shows it. The
    /// needle's brace is the scroll view's own.
    @Test("the page's width is read outside its scroll view")
    func readOutside() throws {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent("Sections/SpacesSection.swift")
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(
            source.contains(
                ".reorderList(reorder)}.scrollPageWidth($pageWidth)"
            )
        )
    }

    /// Both styles are forced on a page that fits, so any host runs
    /// both: the name gives up exactly the legacy scroller's width.
    @Test("the rows leave a legacy scroller its room")
    func rowsLeaveTheGutter() throws {
        let overlay = try #require(Self.nameWidth(.overlay))
        let legacy = try #require(Self.nameWidth(.legacy))
        #expect(
            legacy + LegacyScrollerGutter.width == overlay,
            "legacy \(legacy), overlay \(overlay)"
        )
    }

    /// The first Space's drawn name field, in English.
    private static func nameWidth(_ style: NSScroller.Style) -> CGFloat? {
        let host = NSHostingController(
            rootView: page(model(), width: 508, height: 2600)
                .environment(\.scrollerStyleForced, style)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        settle(host.view)
        return nameField(in: host.view)?.frame.width
    }

    private static func nameField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable,
            field.stringValue == "1"
        {
            return field
        }
        return view.subviews.lazy.compactMap(nameField(in:)).first
    }

    /// The page's drawn content once a window at the widest column
    /// narrowed to the least: a row too wide for the page widens the
    /// scroll view's document.
    private static func size(_ model: SettingsModel) -> CGSize {
        size(at: column) { page(model, width: $0) }
    }

    /// The same for any view that scrolls, `content` given its width.
    static func size(
        at width: CGFloat,
        _ content: (CGFloat) -> some View
    ) -> CGSize {
        func framed(_ width: CGFloat) -> some View {
            content(width)
                .frame(width: width, height: 400)
                .environmentObject(LocalizationManager.shared)
        }
        // A legacy scroller takes its own gutter from the page, but
        // shows only where the page scrolls, so the window is short.
        let gutter =
            NSScroller.preferredScrollerStyle == .legacy
            ? LegacyScrollerGutter.width : 0
        let host = NSHostingController(
            rootView: framed(SettingsTheme.contentMaxWidth)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        settle(host.view)
        host.rootView = framed(width + gutter)
        settle(host.view)
        return document(in: host.view)?.frame.size ?? .zero
    }

    private static func page(
        _ model: SettingsModel,
        width: CGFloat,
        height: CGFloat = 400
    ) -> some View {
        SpacesSection(model: model)
            .frame(width: width, height: height)
            .environmentObject(LocalizationManager.shared)
    }

    private static func settle(_ view: NSView) {
        for _ in 0..<5 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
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
