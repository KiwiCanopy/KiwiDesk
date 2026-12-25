import AppKit

/// What a right-click on the shelf landed on (#1518): the one
/// question that picks a menu's rows above its shelf section.
enum BarHit: Equatable {
    /// A Space Bar item.
    case space(SpaceID)
    /// A chip's `+N` disc.
    case disc(SpaceID)
    /// An app glyph on a Space item: the windows it stands for,
    /// in row order.
    case glyph([WindowID])
    /// An App Bar item: its window, or a collapsed group's.
    case appItem([WindowID])
    /// The lineup cell's right-click, and the list its click
    /// opens (#4230).
    case lineup, lineupList
    /// A section's overflow count.
    case count
    /// The divider between two bars sharing an edge.
    case divider
    /// Empty bar space: a section's background or the plate.
    case empty
}

/// The bars' context menus (#1518) — Core's one instance, handed
/// to every bar view that answers a right-click. `rows` is Core's
/// (`KiwiCore+BarMenus`); a view asks here for its menu and its
/// VoiceOver actions, so the two routes read one row list.
@MainActor
final class BarContextMenus {
    var rows: (BarHit) -> [BarMenuRow] = { _ in [] }
    /// What the rows ask of the GUI; `KiwiCore.barMenuHooks`.
    var hooks = BarMenuHooks()
    /// Quit ‹App›: the app handles its own unsaved work, KiwiDesk
    /// asks nothing (#1518). Pinned inert in `makeTestCore`.
    var terminateApp: @MainActor (pid_t) -> Void = {
        NSRunningApplication(processIdentifier: $0)?.terminate()
    }
    /// The pointer, in Cocoa screen coordinates: the layout
    /// picker's Space is the one on the screen under it (#762).
    /// Pinned in both `makeTestCore` twins.
    var pointer: @MainActor () -> NSPoint = { NSEvent.mouseLocation }

    /// The keyDown firing a row now, if a key fires it: one whose
    /// drawn chord Carbon already answered is dropped (#2869 ▸ 5).
    /// Injected so a test can hand either.
    var keyDown: @MainActor () -> NSEvent? = { KeyCombo.menuKeyDown() }

    func menu(for hit: BarHit) -> NSMenu? {
        let rows = rows(hit)
        guard !rows.isEmpty else { return nil }
        return BarMenu.make(
            rows,
            layoutChar: hooks.layoutChar,
            keyDown: keyDown
        )
    }

    func accessibilityActions(
        for hit: BarHit
    ) -> [NSAccessibilityCustomAction] {
        BarMenu.accessibilityActions(rows(hit))
    }
}

extension NSView {
    /// The menu source of the nearest bar surface above this view
    /// (#1518): a section root or the shelf's own, which its overlay
    /// sets — the one holder, so no view between can drop it.
    var barContextMenus: BarContextMenus? {
        var view = superview
        while let current = view {
            if let surface = current as? BarMenuView {
                return surface.contextMenus
            }
            view = current.superview
        }
        return nil
    }
}

/// A flipped bar view whose right-click opens the menu for `hit`:
/// a section's root and the shelf's own surface, which a click
/// reaches when no item under the pointer answers it.
@MainActor
class BarMenuView: AppBarOverlay.FlippedView {
    weak var contextMenus: BarContextMenus?
    var hit = BarHit.empty
    /// A hit for a point in this view's coordinates that no item
    /// view answers itself — the front-app segment's (#2024).
    var hitAt: (NSPoint) -> BarHit? = { _ in nil }

    override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        return contextMenus?.menu(for: hitAt(point) ?? hit)
    }
}
