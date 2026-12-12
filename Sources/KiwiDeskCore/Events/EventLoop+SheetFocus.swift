import ApplicationServices

/// A sheet an app puts over one of its windows (#3876). macOS lists
/// a sheet in its window's children, never in the app's windows, so
/// it is never tracked; the app's focused-window report naming it
/// is the signal (device, TextEdit, 2026-12-13: 0.5 s after the
/// close press, the app in front or behind). Only the focus channel
/// carries it: an activation report has no element to read.
struct SheetFocus {
    /// The element `element` hangs from as a sheet, nil for any
    /// other element. A seam: no fixture answers AX.
    var readParent: @MainActor (AXUIElement) -> AXUIElement? = {
        SheetFocus.liveParent(of: $0)
    }
    /// Whether a sheet of `pid`'s is awaited, asked before any AX
    /// read, so a report nobody awaits costs nothing.
    var awaits: @MainActor (pid_t) -> Bool = { _ in false }
    /// Hears the tracked window a focused sheet hangs from.
    var onParent: @MainActor (WindowID) -> Void = { _ in }

    @MainActor
    static func liveParent(of element: AXUIElement) -> AXUIElement? {
        guard AXHelper.role(of: element) == kAXSheetRole else {
            return nil
        }
        return AXHelper.attribute(
            element,
            kAXParentAttribute,
            as: AXUIElement.self
        )
    }
}

extension EventLoop {
    /// The tracked window an untracked focused `element` is a sheet
    /// over, resolved from the tracked map alone; nil while no
    /// sheet of `pid`'s is awaited, for an element that is no
    /// sheet, or for one whose parent is not tracked.
    func sheetParent(
        of element: AXUIElement,
        pid: pid_t
    ) -> WindowID? {
        guard sheetFocus.awaits(pid),
            let parent = sheetFocus.readParent(element),
            case .one(let id) = trackedMatch(of: parent, pid: pid)
        else { return nil }
        return id
    }
}
