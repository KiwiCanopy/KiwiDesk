import AppKit
import KiwiDeskCore

/// Where a press began, until it is a click or a drag.
struct SpaceOverviewPress {
    /// Global AX.
    let at: CGPoint
    let space: SpaceID?
    let window: WindowID?
    /// Beside every Space and no chip: a click there closes.
    let isGround: Bool
    /// On "Show live previews…", which acts on the release.
    var isEntry = false
}

/// The pointer and the fingers. "Show live previews…" takes its press; the
/// counts and the names take none: it acts on what is beneath, and
/// beside a Space on nothing.
/// The line at the bottom belongs to no Space and covers any window.
extension SpaceOverviewView {
    override func hitTest(_ point: NSPoint) -> NSView? { self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func track() {
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [
                    .activeAlways, .mouseMoved, .mouseEnteredAndExited,
                    .inVisibleRect,
                ],
                owner: self
            )
        )
    }

    /// The pointer in the screen's own points and as global AX.
    private func points(_ event: NSEvent) -> (local: CGPoint, global: CGPoint)
    {
        let local = convert(event.locationInWindow, from: nil)
        return (
            local,
            CGPoint(
                x: local.x + column.frame.minX,
                y: local.y + column.frame.minY
            )
        )
    }

    override func mouseMoved(with event: NSEvent) {
        let point = points(event).local
        hover(hit(point)?.window)
        hoverEntry(isOn(entry, point))
    }

    override func mouseExited(with event: NSEvent) {
        hover(nil)
        hoverEntry(false)
    }

    private func hoverEntry(_ isOn: Bool) {
        guard isOnEntry != isOn else { return }
        isOnEntry = isOn
        draw()
    }

    private func hover(_ id: WindowID?) {
        guard model.lift == nil, model.hover != id else { return }
        model.hover = id
        model.onChange()
    }

    override func mouseDown(with event: NSEvent) {
        let point = points(event)
        let hit = self.hit(point.local)
        press = SpaceOverviewPress(
            at: point.global,
            space: hit.map { column.spaces[$0.space].id },
            window: hit?.window,
            isGround: hit == nil && !isOnChip(point.local),
            isEntry: isOn(entry, point.local)
        )
    }

    func hit(_ point: CGPoint) -> (space: Int, window: WindowID?)? {
        if isOn(line, point) || isOn(entry, point) { return nil }
        return column.barSpace(at: point).map { ($0, nil) }
            ?? column.hit(point)
    }

    private func isOn(_ chip: NSView, _ point: CGPoint) -> Bool {
        !chip.isHidden && chip.alphaValue > 0 && chip.frame.contains(point)
    }

    private func isOnChip(_ point: CGPoint) -> Bool {
        chips.subviews.contains { isOn($0, point) }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = points(event).global
        if model.lift != nil { return model.drag(to: point) }
        guard let press,
            hypot(point.x - press.at.x, point.y - press.at.y)
                > PressDrag.threshold
        else { return }
        // Spent: after Esc the same press takes nothing up again.
        self.press = nil
        guard let window = press.window,
            model.pickUp(window, at: press.at)
        else { return }
        model.drag(to: point)
    }

    override func mouseUp(with event: NSEvent) {
        defer { press = nil }
        if model.lift != nil { return model.drop() }
        guard let press else { return }
        let (local, point) = points(event)
        if press.isEntry {
            if isOn(entry, local) { model.onPictures() }
            return
        }
        guard
            hypot(point.x - press.at.x, point.y - press.at.y)
                <= PressDrag.threshold
        else { return }
        // ⌘ still held from the opener is none.
        if model.opener.fresh(event.modifierFlags).contains(.command),
            let window = press.window
        {
            return model.togglePick(window)
        }
        if let space = press.space {
            model.click(space, press.window, of: column)
        } else if press.isGround {
            model.onClose()
        }
    }

    override func scrollWheel(with event: NSEvent) {
        // Our own landing replaces macOS's momentum.
        guard event.momentumPhase.isEmpty else { return }
        let phase: SpaceOverviewFingers.Phase
        switch event.phase {
        case []: phase = .wheel
        case .mayBegin, .began: phase = .began
        case .changed: phase = .changed
        case .ended, .cancelled: phase = .ended
        default: return
        }
        model.scroll(
            dx: event.scrollingDeltaX,
            dy: event.scrollingDeltaY,
            at: points(event).global,
            phase,
            time: event.timestamp
        )
    }
}
