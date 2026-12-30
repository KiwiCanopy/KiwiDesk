import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What lets the Settings window go down to 600 pt: every page, with
/// every drawer open, stays in the column that window leaves, beside an
/// always-visible scroll bar and in every catalog (#4152 ▸ lane 8e).
/// It sees a row that widens the page; a word cut inside its row is the
/// parts' tests'. How each drawer is opened or measured:
/// `DrawerCoverTests`. A lazy grid hides a cell wider than its
/// column: `LookCardFitTests` and `loosePartsFit` ask those. An open
/// key sequence is `KeySequenceFitTests`'.
///
/// Main-actor spend: about 60 s alone (2026-12-30), the most of any
/// suite. Every page is mounted once per catalog, since no language is
/// the widest on every row and only a real layout shows the overflow.
@Suite("Every page fits the narrowest window (#4152)", .serialized)
@MainActor
struct EveryPageFitsTests {
    @Test("every page keeps to its column, every drawer open")
    func pagesFit() throws {
        defer { LocalizationManager.shared.select("en") }
        #expect(PageFit.codes.count >= 11)
        for code in PageFit.codes {
            // New models each time: one remembers its open drawers. Made
            // before the language is picked, since a model picks its own.
            let scenes = try Self.scenes()
            LocalizationManager.shared.select(code)
            for scene in scenes {
                let name = scene.name
                scene.prepare()
                let walk = SettingsPageWalk(
                    scene.page,
                    model: scene.model,
                    width: PageFit.column
                )
                defer { walk.close() }
                // Whether a drawer adds anything is no catalog's matter,
                // so English alone asks the quiet ones.
                let quiet = Self.quiet[name, default: []]
                let shut = walk.openDrawers(
                    skipping: code == "en" ? [] : quiet
                )
                let size = walk.document
                #expect(
                    LocalizationManager.shared.selection == code,
                    "\(name) was not measured in \(code)"
                )
                #expect(size.height > 200, "\(code) \(name) drew nothing")
                #expect(
                    size.width <= PageFit.column + 0.5,
                    "\(code) \(name): \(size.width)"
                )
                #expect(shut == (code == "en" ? quiet : []), "\(code) \(name)")
            }
        }
    }

    /// Simple draws no sidebar, so its page has the window's width.
    /// Each card is asked alone: the page's fixed column hides one
    /// that is too wide.
    @Test("Simple's cards fit the narrowest window")
    func simpleFits() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = DrawnPagesFixture.model()
        let checklist = ListPagesFixture.checklist()
        let width =
            SettingsShellWidth.minimum - LegacyScrollerGutter.width
            - 2 * SimpleScreen.sideRoom
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let cards: [(String, AnyView)] = [
                ("keys", AnyView(SimpleKiwiHubKeys(model: model))),
                ("look", AnyView(SimpleLookCard(model: model))),
                ("speed", AnyView(SimpleAnimationsCard(model: model))),
                ("spaces", AnyView(SimpleSpacesCard(model: model))),
                ("apps", AnyView(SimpleShortcutCards(model: model))),
                ("checklist", AnyView(SimpleMacChecklist(model: checklist))),
                ("support", AnyView(SupportStrip(model: model))),
            ]
            for (name, card) in cards {
                let size = NSHostingController(
                    rootView: card.environmentObject(
                        LocalizationManager.shared
                    )
                )
                .sizeThatFits(in: CGSize(width: width, height: 9000))
                #expect(size.height > 20, "\(code) \(name) drew nothing")
                #expect(
                    size.width <= width + 0.5,
                    "\(code) \(name): \(size.width) in \(width)"
                )
            }
        }
    }

    /// `sizeThatFits` reports a part too wide for what it is offered, or
    /// `simpleFits`, `luaEditorFits` and `loosePartsFit` prove nothing.
    @Test("a part too wide for its width shows in its measure")
    func measureSeesAnOverflow() {
        LocalizationManager.shared.select("en")
        let model = DrawnPagesFixture.model()
        let parts: [AnyView] = [
            // The look card itself shrinks: its tiles scroll sideways.
            AnyView(
                SimpleCard(title: "") {
                    Color.clear.frame(width: 700, height: 20)
                }
            ),
            AnyView(LuaEditorTab(model: model)),
            AnyView(
                Self.areaEditor(model, split: DrawnPagesFixture.displays[1])
            ),
            AnyView(
                FirstRunBanner(model: model, visible: .constant(true))
            ),
        ]
        for (index, part) in parts.enumerated() {
            let size = NSHostingController(
                rootView: part.environmentObject(LocalizationManager.shared)
            )
            .sizeThatFits(in: CGSize(width: 60, height: 9000))
            #expect(size.width > 62, "part \(index)")
        }
    }

    /// The Lua editor draws no sidebar either; its button keeps its
    /// words and the sentence wraps beside it.
    @Test("the Lua editor's header fits the narrowest window")
    func luaEditorFits() {
        defer { LocalizationManager.shared.select("en") }
        let model = makeTestModel()
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for forced in [false, true] {
                model.forcedLuaEditor = forced
                let size = NSHostingController(
                    rootView: LuaEditorTab(model: model)
                        .environmentObject(LocalizationManager.shared)
                )
                .sizeThatFits(
                    in: CGSize(width: SettingsShellWidth.minimum, height: 400)
                )
                #expect(size.height > 60, "\(code) drew nothing")
                #expect(size.width <= SettingsShellWidth.minimum, "\(code)")
            }
        }
    }

    private static func areaEditor(
        _ model: SettingsModel,
        split: Display
    ) -> ScreenAreaEditor {
        ScreenAreaEditor(
            model: model,
            display: split,
            area: model.editableSplit(of: split).areas.first?.id,
            rename: .constant(nil),
            sizes: .constant(nil),
            givingWay: .constant([]),
            percent: .constant(true),
            select: { _ in }
        )
    }

    /// What stands over a page or opens on a click, asked alone.
    @Test("the area editor, the first-run banner and the part switch fit")
    func loosePartsFit() {
        defer { LocalizationManager.shared.select("en") }
        let model = DrawnPagesFixture.model()
        let split = DrawnPagesFixture.displays[1]
        #expect(
            model.editableSplit(of: split).areas.count > 1,
            "the fixture split no screen"
        )
        // Its label and a few letters of the filter beside the switch.
        let filter: CGFloat = 140
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let editor = Self.areaEditor(model, split: split)
            let banner = FirstRunBanner(
                model: model,
                visible: .constant(true)
            )
            let parts: [(String, AnyView, CGFloat)] = [
                ("editor", AnyView(editor), PageFit.interior),
                (
                    "banner", AnyView(banner),
                    PageFit.column - 2 * SettingsMetrics.paneInset
                ),
            ]
            for (name, part, width) in parts {
                let size = NSHostingController(
                    rootView: part.environmentObject(
                        LocalizationManager.shared
                    )
                )
                .sizeThatFits(in: CGSize(width: width, height: 2000))
                #expect(size.height > 40, "\(code) \(name) drew nothing")
                #expect(
                    size.width <= width + 0.5,
                    "\(code) \(name): \(size.width) in \(width)"
                )
            }
            let picker = PageFit.natural(
                SegmentedPicker(
                    spokenLabel: "",
                    reservesWeight: true,
                    selection: .constant(ShortcutsSegment.builtIn),
                    options: ShortcutsSegment.allCases.map { ($0.title, $0) }
                )
            )
            #expect(
                picker + 12 + filter
                    <= PageFit.column - 2 * SettingsMetrics.paneInset,
                "\(code) part switch: \(picker)"
            )
        }
    }

    /// A lineup's cell cuts its words before it widens the page, so
    /// its grid's least is held against the words.
    @Test("a lineup's cell shows its words whole at its grid's least")
    func lineupCellWordsFit() {
        let model = DrawnPagesFixture.model()
        defer { LocalizationManager.shared.select("en") }
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let cell = PageFit.natural(
                LineupCellPicker(
                    model: model,
                    lineup: LineupFixture.lineup("Work", [:]),
                    cell: LineupCell(
                        slot: LineupFixture.left,
                        space: nil,
                        state: .empty
                    ),
                    places: model.lineupPlaces,
                    editable: true
                )
            )
            #expect(
                cell > 60 && cell <= LineupRow.cellMinimum,
                "\(code): \(cell)"
            )
        }
    }

    /// The walk sees each page too wide, or `pagesFit` proves nothing:
    /// a column no page can take. Screens wraps its words and scales
    /// its picture, so only its insets hold their width.
    @Test("a column too narrow for a page shows in the walk")
    func walkSeesAnOverflow() throws {
        let models = try Self.models()
        LocalizationManager.shared.select("en")
        for page in SettingsDestination.allCases {
            let model = try #require(models[page])
            let width: CGFloat = page == .screens ? 40 : 120
            let walk = SettingsPageWalk(page, model: model, width: width)
            defer { walk.close() }
            #expect(walk.document.width > width + 2, "\(page)")
        }
    }
}
