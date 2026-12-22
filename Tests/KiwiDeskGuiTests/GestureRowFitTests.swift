import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A gesture row reads whole at the narrowest page column (#4152 ▸
/// 2b, ui-designer): its gesture line holds the gesture pop-up, the
/// key well and the trash, and its action line holds every action
/// face a row can wear at its natural width, under a legacy scroller
/// and in every shipped catalog. It cannot see a padding added
/// outside the two insets read here, nor a user's own Lua or app
/// name, which may truncate.
///
/// Main-actor spend: two hosted gesture lists and two hosted action
/// pop-ups per catalog; the faces are measured as text.
@Suite("Gesture rows fit the narrowest column (#4152)")
@MainActor
struct GestureRowFitTests {
    /// The card's interior at the narrowest column, less a showing
    /// legacy scroller.
    private static var interior: CGFloat {
        SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }

    /// The action line of a row or a direction sub-row: past the
    /// pop-up's edge, or past the directions' rail and an arrow,
    /// whichever is deeper.
    private static var actionLine: CGFloat {
        let direction =
            GestureListRow.disclosureWidth + GestureIcon.width
            + 2 * GestureListRow.columnGap
        return interior - max(GestureListRow.textIndent, direction)
    }

    /// An axis row's action line, past the rail and the axis row's
    /// own indent; it shows a family or "Per direction" alone.
    private static var axisLine: CGFloat {
        interior - GestureListRow.disclosureWidth
            - GestureListRow.columnGap - GestureListRow.textIndent
    }

    private static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    @Test("the gesture line fits in every catalog")
    func gestureLineFits() {
        defer { LocalizationManager.shared.select("en") }
        #expect(Self.codes.count >= 11)
        let model = makeTestModel()
        let catalog = SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        )
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            for device in [GestureInput.Device.mouse, .trackpad] {
                let width = listWidth(model, device, catalog)
                #expect(width > 200, "\(code) \(device) measured nothing")
                #expect(
                    width <= Self.interior,
                    "\(code) \(device): \(width) in \(Self.interior)"
                )
                // Any offered gesture in the widest seeded one's place:
                // the pop-up is as wide as its own name.
                let seeded = Self.seededNames(model, device)
                let line = width - (seeded.map(Self.textWidth).max() ?? 0)
                #expect(seeded.count > 2, "\(code) \(device) seeded none")
                for input in GestureListEdits.inputs(on: device) {
                    let name = GestureListWords.input(input)
                    let fits = line + Self.textWidth(name)
                    #expect(
                        fits <= Self.interior,
                        "\(code) “\(name)”: \(fits) in \(Self.interior)"
                    )
                }
            }
        }
    }

    @Test("every action face fits its line in every catalog")
    func actionFacesFit() {
        defer { LocalizationManager.shared.select("en") }
        let model = makeTestModel()
        let catalog = SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        )
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            let chrome = triggerChrome(catalog)
            let faces = Self.faces(catalog)
            #expect(faces.count > 40, "\(code) listed \(faces.count)")
            for face in faces {
                let width = Self.textWidth(face) + chrome
                #expect(
                    width <= Self.actionLine,
                    "\(code) “\(face)”: \(width) in \(Self.actionLine)"
                )
            }
            for face in Self.axisFaces {
                let width = Self.textWidth(face) + chrome
                #expect(
                    width <= Self.axisLine,
                    "\(code) “\(face)”: \(width) in \(Self.axisLine)"
                )
            }
        }
    }

    /// The gestures a card's seeded rows wear.
    private static func seededNames(
        _ model: SettingsModel,
        _ device: GestureInput.Device
    ) -> [String] {
        GestureListEdits.rows(
            in: model.gestureLayerMap,
            on: device,
            scope: model.gestureScope
        ).map { GestureListWords.input(GestureListEntry($0).key.input) }
    }

    /// The width a card's rows ask for, every row open.
    private func listWidth(
        _ model: SettingsModel,
        _ device: GestureInput.Device,
        _ catalog: SequenceActionCatalog
    ) -> CGFloat {
        let entries = GestureListEdits.rows(
            in: model.gestureLayerMap,
            on: device,
            scope: model.gestureScope
        ).map { GestureListEntry($0) }
        let offered = GestureListEdits.inputs(on: device)
        let list = VStack(alignment: .leading, spacing: 10) {
            ForEach(entries) { entry in
                GestureListRow(
                    model: model,
                    entry: .constant(entry),
                    others: [],
                    offered: offered,
                    catalog: catalog,
                    open: .constant(Set(entries.map(\.id))),
                    onUnbound: {},
                    onRemove: {}
                )
            }
        }
        let hosted = list.environmentObject(RecorderCoordinator())
        return NSHostingController(rootView: hosted)
            .sizeThatFits(in: CGSize(width: Self.interior, height: 4000))
            .width
    }

    /// What the action pop-up draws beside its title, measured from
    /// two hosted triggers so the text measure is held to the drawing.
    private func triggerChrome(_ catalog: SequenceActionCatalog) -> CGFloat {
        func hosted(_ title: String) -> CGFloat {
            let menu = SequenceActionMenu(
                face: SequencePickFace(
                    id: UUID(),
                    kind: .navigation,
                    lua: "",
                    title: title
                ),
                catalog: catalog,
                spokenLabel: title,
                pins: [],
                onPick: { _ in },
                request: .constant(nil)
            )
            return NSHostingView(rootView: menu.fixedSize())
                .fittingSize.width
        }
        let short = GestureListWords.chooseAction
        let long = short + " " + short + " " + short
        let a = hosted(short) - Self.textWidth(short)
        let b = hosted(long) - Self.textWidth(long)
        #expect(abs(a - b) < 2, "the text measure strays: \(a) vs \(b)")
        #expect(a > 0, "the trigger measured nothing")
        return max(a, b)
    }

    /// Every face a row's or a direction's action pop-up shows from
    /// the app: the catalogue's commands, the grabs, an axis face
    /// and the empty pick.
    private static func faces(_ catalog: SequenceActionCatalog) -> [String] {
        catalog.groups.flatMap(\.commands).map(\.resolvedLabel)
            + ModifierDragAction.allCases.map(GestureListWords.grab)
            + axisFaces + [GestureListWords.chooseAction]
    }

    /// What an axis row's pop-up shows: a family, or the words for
    /// a split.
    private static var axisFaces: [String] {
        let inputs = GestureInput.allCases.filter {
            !$0.directions.isEmpty
        }
        return GestureFamily.allCases.map(GestureListWords.family)
            + inputs.map(GestureListWords.perDirection)
    }

    private static func textWidth(_ text: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        return (text as NSString).size(withAttributes: [.font: font])
            .width
    }
}
