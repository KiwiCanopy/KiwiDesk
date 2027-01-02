import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Clipboard side drawn in KiwiHub (#4167): inside its ceiling in
/// every state, and wired to what the model holds.
@Suite("Clipboard side drawing (#4167)")
@MainActor
struct ClipboardSideRenderTests {
    private func height(_ model: JumpModel) -> CGFloat {
        let view = JumpPanelView(
            model: model,
            presence: PanelPresence(reduceMotion: true),
            width: JumpPanelView.width
        )
        let host = NSHostingView(
            rootView: LocaleScopedRoot { view }
                .environmentObject(LocalizationManager.shared)
        )
        host.sizingOptions = JumpPanelController.hostingSizing
        return host.fittingSize.height
    }

    private func many() -> [ClipboardItem] {
        var items: [ClipboardItem] = []
        for place in 0..<60 {
            let kind: ClipboardKind =
                place.isMultiple(of: 5) ? .image : .text
            let ago: Double = Double(place) * 7_200
            items.append(
                ClipboardSideRig.item(
                    "item \(place)",
                    kind: kind,
                    ago: ago,
                    favorite: place.isMultiple(of: 9)
                )
            )
        }
        return items
    }

    @Test("a long history stays inside the ceiling, warned or not")
    func ceiling() async {
        let rig = ClipboardSideRig(many())
        await rig.open()
        let ceiling = rig.model.room.height(.compact).rounded(.up)
        for state in [ClipboardRecordingState.recording, .readsDenied] {
            for locale in LocalizationManager.shared.available {
                LocalizationManager.shared.select(locale)
                rig.model.clipboard?.recording = state
                let drawn = height(rig.model)
                #expect(drawn <= ceiling, "\(state) \(locale): \(drawn)")
            }
        }
        LocalizationManager.shared.select("en")
    }

    @Test("a short list takes only the room its rows need")
    func short() async {
        LocalizationManager.shared.select("en")
        let one = ClipboardSideRig([ClipboardSideRig.item()])
        await one.open()
        let two = ClipboardSideRig([
            ClipboardSideRig.item(), ClipboardSideRig.item(),
        ])
        await two.open()
        #expect(
            abs(height(two.model) - height(one.model) - JumpRowView.height)
                < 1
        )
    }

    @Test("a history that cannot be read says why and offers a retry")
    func unavailable() async {
        var rigs: [ClipboardSideRig] = []
        for reason in [ClipboardReading.Reason.key, .settings] {
            let rig = ClipboardSideRig([])
            rig.reading = .unavailable(reason)
            await rig.open()
            rigs.append(rig)
            #expect(rig.side?.retries == (reason == .key))
        }
        LocalizationManager.shared.select("en")
        let heights = rigs.map { height($0.model) }
        // The button stands under the key's sentence alone.
        #expect(heights[0] > heights[1] + 15)
    }

    /// The line at its fullest: every kind, a type and a date (#4640).
    @Test("the chips fit one line in every language")
    func chipsFit() async {
        let rig = ClipboardSideRig([ClipboardSideRig.item()])
        await rig.open()
        for locale in LocalizationManager.shared.available {
            LocalizationManager.shared.select(locale)
            var widths: [CGFloat] = []
            for type in ClipboardFileType.allCases {
                rig.model.clipboard?.filters = ClipboardFilters(
                    kinds: Set(ClipboardKind.allCases),
                    span: .last30Days
                )
                rig.model.clipboard?.filters.pick(type)
                let line = NSHostingView(
                    rootView: ClipboardChips(model: rig.model).fixedSize()
                )
                widths.append(line.fittingSize.width)
            }
            let (least, most) = (widths.min() ?? 0, widths.max() ?? 0)
            // The type's own chip is drawn: nothing else here changes.
            #expect(most > least + 10, "\(locale)")
            #expect(most <= JumpPanelRoom.fieldWidth, "\(locale)")
        }
        LocalizationManager.shared.select("en")
    }

    /// The two that never shed, in the row's own room.
    @Test("↩ and ⇧↩ fit the footer in every language")
    func footerFits() async {
        let rig = ClipboardSideRig([ClipboardSideRig.item()])
        await rig.open()
        let room =
            JumpPanelRoom.fieldWidth
            - 2 * JumpFooterRow<EmptyView, EmptyView>.inset
        for locale in LocalizationManager.shared.available {
            LocalizationManager.shared.select(locale)
            let footer = JumpFooter(
                scope: .clipboard,
                clipboard: rig.side.map(ClipboardFooterState.init)
            )
            #expect(footer.keeps == 2)
            // The third too, so a first look finds plain text.
            let line = NSHostingView(
                rootView: footer.row(Array(footer.hints.prefix(3)))
                    .font(.caption)
            )
            #expect(line.fittingSize.width <= room, "\(locale)")
        }
        LocalizationManager.shared.select("en")
    }

    @Test("a paste waits for the panel to be off the screen")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let controller = try squash("Jump/JumpPanelController+Clipboard.swift")
        #expect(
            controller.contains(
                "presence.onOrderOut={[core]inafter()"
                    + "guard!press.copieselse{returnSelf.announceCopied()}"
                    + "Task{letend=awaitcore.pasteClipboardPick("
            )
        )
        #expect(
            controller.contains(
                "presence.onOrderOut={[weakmodel]inmodel?.dropClipboard()}"
            )
        )
        // Without it a long search shows nothing before it ends.
        #expect(
            controller.contains(
                "searchClipboard(query,appNames:names){awaitonPart($0)}"
            )
        )
        let entrance = try squash("PanelEntrance.swift")
        #expect(entrance.components(separatedBy: "orderOut(nil)").count == 3)
        #expect(entrance.components(separatedBy: "onOrderOut()").count == 3)
        #expect(
            try squash("AppDelegate+KiwiHub.swift").contains(
                "core.onClipboardChange={[weakself,weakjumpPanel]in"
                    + "jumpPanel?.clipboardChanged()"
            )
        )
        let list = try squash("Jump/ClipboardSideView.swift")
        #expect(
            list.contains(
                "modifiers:model.pickModifiers(NSEvent.modifierFlags)"
            )
        )
        #expect(list.contains(".equatable()"))
        // Rows fill (#3210).
        #expect(
            try squash("Jump/ClipboardRowView.swift").contains(
                "ifdrawn.isSelected{shape.fill(paint.fill(paint.selection))"
            )
        )
    }
}
