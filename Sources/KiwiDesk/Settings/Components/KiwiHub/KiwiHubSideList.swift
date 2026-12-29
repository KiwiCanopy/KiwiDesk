import AppKit
import KiwiDeskCore
import SwiftUI

/// KiwiHub's sides in their ⇥ order (#4166), on `LayoutCycleList`'s
/// row: drag handle, checkbox, symbol and name, the shortcut at the
/// trailing edge. An off side keeps its place and dims; the last side
/// on greys its box with the reason under it. Move Up and Move Down
/// ride `rowActions`.
struct KiwiHubSideList: View {
    @ObservedObject var model: SettingsModel
    @State private var dragOrder: [KiwiHubSide]?
    @State private var dragged: KiwiHubSide?
    @State private var rowFrames: [KiwiHubSide: CGRect] = [:]
    @FocusState private var focused: KiwiHubSide?
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlActiveState) private var activeState

    private static let listSpace = "kiwiHubSideList"
    private static let handleWidth: CGFloat = 20
    private static let spacing: CGFloat = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(order, id: \.self) { item($0) }
        }
        .coordinateSpace(name: Self.listSpace)
        .onPreferenceChange(ItemFrames.self) { rowFrames = $0 }
        .onChange(of: activeState) { _, now in
            // Deactivating mid-drag skips onEnded, so commit here
            // (#299).
            if now != .key, dragged != nil { endDrag() }
        }
        .onChange(of: focused) { _, now in
            // A click focuses a greyed row; it does not ring it.
            guard now != nil else { return }
            if ClickBornFocus.isClickBorn(focusMayBeADescendant: false) {
                focused = nil
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(SettingsCatalog.kiwiHub.sides.text)
    }

    private var stored: [KiwiHubSide] {
        model.appWide.kiwiHubSides.ordered
    }

    private var order: [KiwiHubSide] { dragOrder ?? stored }

    /// `init.lua` owns the sides and their order.
    private var locked: Bool { model.kiwiHubSidesReason != nil }

    /// The Clipboard switch is this Mac's own file, so it stays live
    /// where `init.lua` owns the rest (#4167).
    private func live(_ side: KiwiHubSide) -> Bool {
        isEnabled && (side == .clipboard || !locked)
    }

    /// The last side on, whose box greys; under `init.lua` the card's
    /// own reason stands alone.
    private func held(_ side: KiwiHubSide) -> Bool {
        isEnabled && !locked && model.appWide.kiwiHubSides.isLast(side)
    }

    private var minimum: String {
        model.isKiwiHubSideOn(.clipboard)
            ? KiwiHubSideWords.minimumBesideClipboard
            : KiwiHubSideWords.minimum
    }

    /// Why a box greys, nil where it answers.
    private func boxReason(_ side: KiwiHubSide) -> String? {
        if held(side) { return minimum }
        guard side == .clipboard else { return nil }
        if model.core.isDeletingClipboard {
            return ClipboardHistoryWords.deleting
        }
        // A newer KiwiDesk's file is not this one's to write.
        return model.clipboard.problem == .newerFormat
            ? ClipboardHistoryWords.newer : nil
    }

    /// Why the row or its box greys, empty where both answer.
    private func rowReason(_ side: KiwiHubSide) -> String {
        isEnabled && !live(side)
            ? GeneralGateHelp.sentence(for: .luaOwned)
            : boxReason(side) ?? ""
    }

    private func item(_ side: KiwiHubSide) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // A greyed box takes no focus, so the row holds it then
            // for the row menu's chord.
            row(side)
                .focusable(held(side))
                .focused($focused, equals: side)
                // The held row's element alone reads dimmed: the row
                // keeps its focus, drag and menu.
                .environment(\.isEnabled, live(side))
                // One element, so VoiceOver finds the row menu on it,
                // named here: a label on the box loses to the chord's.
                .accessibilityElement(children: .combine)
                .accessibilityLabel(spoken(side))
                .disabled(held(side))
                .rowActions { actions(side) }
                .modifier(
                    GreyOut(
                        active: isEnabled && !live(side),
                        help: GeneralGateHelp.sentence(for: .luaOwned)
                    )
                )
                // Outermost, or an idle `GreyOut`'s empty help takes
                // the box's reason from VoiceOver.
                .help(rowReason(side))
            if held(side) { note(minimum) }
            if side == .windows, !model.isKiwiHubSideOn(side) {
                note(KiwiHubSideWords.lastAppOff)
            }
            if side == .clipboard {
                ClipboardSideNotes(model: model)
                    .padding(.leading, Self.handleWidth + Self.spacing)
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, Self.handleWidth + Self.spacing)
    }

    private func row(_ side: KiwiHubSide) -> some View {
        HStack(spacing: Self.spacing) {
            handle(side)
            box(side)
            Spacer(minLength: 8)
            chord(side).dimsWhenDisabled()
        }
        .frame(height: LayoutCycleList.rowHeight)
        .contentShape(Rectangle())
        .background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ItemFrames.self,
                    value: [side: proxy.frame(in: .named(Self.listSpace))]
                )
            }
        )
    }

    /// The box alone greys on the last side, whose name stays in full
    /// ink: it is the one side that is on.
    private func box(_ side: KiwiHubSide) -> some View {
        HStack(spacing: Self.spacing) {
            Toggle(
                isOn: Binding(
                    get: { model.isKiwiHubSideOn(side) },
                    set: { tick(side, on: $0) }
                )
            ) { EmptyView() }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .modifier(
                GreyOut(
                    active: boxReason(side) != nil,
                    help: boxReason(side) ?? ""
                )
            )
            name(side)
        }
    }

    /// The box's label, drawn beside it: a click on it ticks the box.
    private func name(_ side: KiwiHubSide) -> some View {
        let on = model.isKiwiHubSideOn(side)
        return HStack(spacing: Self.spacing) {
            GlyphImage(ShortcutsReferenceBuilder.sideSymbol(side))
                .frame(width: 18)
                .foregroundStyle(
                    on ? SettingsTheme.ink2 : SettingsTheme.ink3
                )
            Text(side.title)
                .foregroundStyle(
                    on ? SettingsTheme.ink : SettingsTheme.ink3
                )
        }
        .dimsWhenDisabled()
        .contentShape(Rectangle())
        .onTapGesture {
            guard live(side), boxReason(side) == nil else { return }
            tick(side, on: !on)
        }
        .accessibilityHidden(true)
    }

    /// The box and its name write through here alone.
    private func tick(_ side: KiwiHubSide, on: Bool) {
        model.setKiwiHubSide(side, on: on)
    }

    /// The row's name: its side, its place, its shortcut.
    private func spoken(_ side: KiwiHubSide) -> String {
        let list = stored
        let name =
            list.firstIndex(of: side).map {
                LayoutCycleWords.placed(side.title, $0, of: list.count)
            } ?? side.title
        return KiwiHubSideWords.row(
            name,
            key: opener(side)?.spoken ?? SimpleKiwiHubKeys.noKey
        )
    }

    private func opener(_ side: KiwiHubSide) -> RenderedChord? {
        ShortcutsOpenBinding.openerChord(core: model.core, of: side)
    }

    /// The side's shortcut as it runs; an off side's still shows, as
    /// the one that comes back with it.
    @ViewBuilder private func chord(_ side: KiwiHubSide) -> some View {
        if let chord = opener(side) {
            ChordKeycap(
                text: chord.drawn,
                dimmed: !model.isKiwiHubSideOn(side)
            )
            .accessibilityHidden(true)
        } else {
            Text(SimpleKiwiHubKeys.noKey)
                .foregroundStyle(SettingsTheme.ink3)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func actions(_ side: KiwiHubSide) -> some View {
        Button(LayoutCycleWords.moveUp) { step(side, by: -1) }
            .disabled(locked || side == stored.first)
        Button(LayoutCycleWords.moveDown) { step(side, by: 1) }
            .disabled(locked || side == stored.last)
    }

    private func step(_ side: KiwiHubSide, by offset: Int) {
        withAnimation(reduceMotion ? nil : SpaceReorder.spring) {
            model.stepKiwiHubSide(side, by: offset)
        }
    }

    // MARK: - Drag

    private var movable: Bool { isEnabled && !locked }

    /// `LayoutCycleList`'s handle: the pointer's y alone, and cursor
    /// changes through `set()`, never push/pop (gui-swiftui.md).
    private func handle(_ side: KiwiHubSide) -> some View {
        Image(systemName: "line.3.horizontal")
            .foregroundStyle(SettingsTheme.ink2)
            .frame(width: Self.handleWidth, height: 22)
            .contentShape(Rectangle())
            .help(movable ? LayoutCycleWords.dragHelp : "")
            .accessibilityHidden(true)
            .onHover { inside in
                guard movable, dragged == nil else { return }
                (inside ? NSCursor.openHand : .arrow).set()
            }
            .onDisappear {
                // A cancelled drag skips onEnded, so commit here.
                guard dragged == side else { return }
                endDrag()
            }
            .gesture(drag(side), including: movable ? .all : .none)
            .dimsWhenDisabled()
            .modifier(GreyOut(active: !movable))
    }

    private func drag(_ side: KiwiHubSide) -> some Gesture {
        DragGesture(coordinateSpace: .named(Self.listSpace))
            .onChanged { value in
                if dragged == nil {
                    dragged = side
                    dragOrder = stored
                    NSCursor.closedHand.set()
                }
                retarget(side, at: value.location.y)
            }
            .onEnded { _ in endDrag() }
    }

    /// Commits the dragged order once and resets the drag.
    private func endDrag() {
        NSCursor.arrow.set()
        if let order = dragOrder { model.reorderKiwiHubSides(order) }
        dragOrder = nil
        dragged = nil
    }

    /// Swaps once the pointer crosses the candidate's midpoint, so a
    /// swap never oscillates.
    private func retarget(_ side: KiwiHubSide, at y: CGFloat) {
        var order = order
        guard
            let candidate = rowFrames.first(where: {
                $0.key != side && $0.value.minY <= y
                    && y <= $0.value.maxY
            }),
            let from = order.firstIndex(of: side),
            let to = order.firstIndex(of: candidate.key),
            to > from
                ? y >= candidate.value.midY
                : y <= candidate.value.midY
        else { return }
        withAnimation(reduceMotion ? nil : SpaceReorder.spring) {
            order.move(
                fromOffsets: IndexSet(integer: from),
                toOffset: to > from ? to + 1 : to
            )
            dragOrder = order
        }
    }

    private struct ItemFrames: PreferenceKey {
        static var defaultValue: [KiwiHubSide: CGRect] { [:] }
        static func reduce(
            value: inout [KiwiHubSide: CGRect],
            nextValue: () -> [KiwiHubSide: CGRect]
        ) {
            value.merge(nextValue()) { _, new in new }
        }
    }
}
