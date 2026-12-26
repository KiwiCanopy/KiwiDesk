import AppKit

/// The menu bar icon's end of the update popup (#4305): where the
/// popup hangs, and what Core hears as it opens and closes.
struct UpdatePopupDoor {
    /// The icon's frame in screen points; nil where it has no place
    /// on screen, and the update window then opens instead.
    var anchor: @MainActor () -> NSRect? = { nil }
    /// Keys the panel without activating KiwiDesk, while it is
    /// still wanted: `PanelHandBack.present`, which owns the order.
    var present:
        @MainActor (NSWindow, @escaping @MainActor () -> Bool) -> Void = {
            _,
            _ in
        }
    /// Whether the menu bar holds the icon highlighted, and so tells
    /// it of no further left press (`StatusItemHandle.pressRuns`).
    var pressRuns: @MainActor () -> Bool = { false }
    var onOpen: @MainActor () -> Void = {}
    var onClose: @MainActor () -> Void = {}
}

/// What the status item asks of the channel for the popup (#4305);
/// `UpdatePromptDriver` answers it.
@MainActor
protocol UpdatePopupChannel: AnyObject {
    /// Whether the icon's next click opens the popup rather than
    /// the menu: once per version, while its offer waits unseen.
    /// Read at render like `updatePending`, never stored.
    var popupOwed: Bool { get }
    var popupDoor: UpdatePopupDoor { get set }
    /// The icon or its menu row was pressed: the held offer opens
    /// under the icon, or a fresh check does.
    func openFromIcon()
    /// The icon was pressed while its popup is open.
    func closeFromIcon()
}
