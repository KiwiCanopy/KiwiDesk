import AppKit
import KiwiDeskCore

/// What the pointer lifts in KiwiHub (#2365): the item under it,
/// grey, while the green selection stays where the keys or a
/// click put it.
enum JumpHover: Equatable {
    case row(Int)
    case item(ViewPickList.Pick)
    /// A tile of the Windows side's app strip (#3135).
    case tile(Int)
    /// The Desktops side (#3209): a Space's line, a window's icon.
    case place(DesktopsPlace)
    case window(WindowID)
    /// A lineup on the overview's strip (#4229).
    case lineup(String)
    /// The Clipboard side (#4167): an item's row, a chip.
    case clip(UUID)
    case clipChip(ClipboardChip)

    /// Whether `target` draws the lift: the item under the pointer,
    /// never the selected one, whose accent wins (#1173), and never
    /// one a click would leave alone — the lift promises the click
    /// (owner ruling 2026-10-17).
    static func lifts(
        _ target: JumpHover,
        hover: JumpHover?,
        selected: Bool,
        clickable: Bool
    ) -> Bool {
        hover == target && !selected && clickable
    }

    /// The row a held ⇧ or ⌥ speaks for (#2808, #2885): the lifted
    /// row, which its click would act on, else the selection, which
    /// ↩ acts on — one row at a time, its route or its refusal.
    static func actedRow(hover: JumpHover?, selection: Int?) -> Int? {
        guard case .row(let index) = hover,
            lifts(
                .row(index),
                hover: hover,
                selected: index == selection,
                clickable: true
            )
        else { return selection }
        return index
    }
}

extension JumpModel {
    /// The pointer over a row lifts it, on a real move only
    /// (#2229, #2365): a row that slides under a still pointer — the
    /// panel opening there, a re-rank, a scroll — lights nothing.
    func hoverRow(_ index: Int, pointer: CGPoint) {
        guard scope == .windows else { return }
        noteHover(.row(index), pointer: pointer)
    }

    func hoverTile(_ index: Int, pointer: CGPoint) {
        guard scope == .windows else { return }
        noteHover(.tile(index), pointer: pointer)
    }

    func hoverItem(_ pick: ViewPickList.Pick, pointer: CGPoint) {
        guard scope == .view else { return }
        noteHover(.item(pick), pointer: pointer)
    }

    /// The pointer over a Desktops title, line or icon (#3209). An
    /// icon sits inside its line and both report each move, so the
    /// icon keeps the lift while it is under the pointer.
    func hoverDesktops(_ target: JumpHover, pointer: CGPoint) {
        guard scope == .desktops else { return }
        switch (target, hover) {
        case (.place(let place), .window(let id)):
            if holds(place, id) { return }
        case (.window(let id), .place(let place)):
            if holds(place, id) {
                return noteHover(target, pointer: pointer, inside: hover)
            }
        default:
            break
        }
        noteHover(target, pointer: pointer)
    }

    /// Whether `place`'s line lists window `id`.
    private func holds(_ place: DesktopsPlace, _ id: WindowID) -> Bool {
        desktops?.state.line(place)?.windows.contains { $0.id == id } == true
    }

    /// The pointer left `target`.
    func endHover(_ target: JumpHover) {
        if hover == target { clearHover() }
    }
}
