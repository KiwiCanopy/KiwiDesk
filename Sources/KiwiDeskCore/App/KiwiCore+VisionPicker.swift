import AppKit

/// KiwiVision steps aside while macOS's window-sharing picker is
/// open (#3968): the picker lays its Share This Window button on
/// each window, below the plates. The picker is Control Center's,
/// whose windows enter the list as it opens and leave as it closes
/// (macOS 27.3). WindowServer's creates and destroys only say WHEN
/// to look — they repeat, so they are never counted — and the list
/// says whether it is open.
extension KiwiCore {
    /// How long a create or destroy waits for its burst.
    nonisolated static let pickerCheckDelay: Duration = .milliseconds(100)
    /// How often an open picker is looked for again, so a lost
    /// destroy never leaves KiwiVision aside; nothing looks while
    /// none is open.
    nonisolated static let pickerRecheck: Duration = .seconds(1)
    /// The process that draws the picker.
    static let pickerApp = "com.apple.controlcenter"

    /// The layers it always draws on: a backdrop one below the
    /// normal windows and a button on each of them. A window on a
    /// higher layer gets its button there, and never alone.
    static let pickerLayers = -1...0

    /// Whether the picker is open: Control Center draws a window
    /// among the apps' own. Its panel and the menu bar's items sit
    /// higher. Each process is looked up once while it stays
    /// listed, since a lookup asks LaunchServices (#1936); one that
    /// answered nothing is asked again, or a moment's nil would
    /// hide the picker (#1785).
    private func findSharingPicker() -> Bool {
        let owners = Set(
            vision.listWindows().lazy
                .filter { Self.pickerLayers.contains($0.layer) }
                .map(\.pid)
        )
        let known = vision.picker.bundles
        var bundles: [pid_t: String] = [:]
        for pid in owners {
            bundles[pid] =
                known[pid] ?? eventLoop.bundle(of: pid, lookingUp: true)
        }
        vision.picker.bundles = bundles
        return bundles.values.contains(Self.pickerApp)
    }

    /// A WindowServer create or destroy of another app's window:
    /// one that may open or close the picker owes a look, a burst
    /// one. Reads nothing here: this runs in the port's drain.
    func noteVisionPickerChange(
        _ change: SkyLightWindowLifecycle.Change,
        id: WindowID
    ) {
        guard vision.isOn,
            (change == .destroyed) == vision.picker.isOpen
        else { return }
        if change == .created { vision.picker.created.insert(id) }
        guard !vision.picker.checkOwed else { return }
        vision.picker.checkOwed = true
        scheduleVisionPickerCheck(after: Self.pickerCheckDelay)
    }

    /// Reads whether the picker is open and files it, looking again
    /// while it is; true where it changed. Reads nothing while
    /// KiwiVision is off.
    @discardableResult
    func readVisionPicker() -> Bool {
        let wasOpen = vision.picker.isOpen
        vision.picker.checkOwed = false
        vision.picker.created = []
        vision.picker.isOpen = vision.isOn && findSharingPicker()
        if vision.picker.isOpen {
            scheduleVisionPickerCheck(after: Self.pickerRecheck)
        } else {
            deferred.cancel(.visionPicker)
        }
        guard vision.picker.isOpen != wasOpen else { return false }
        onLog(
            "KiwiVision: window-sharing picker "
                + (vision.picker.isOpen ? "open" : "gone")
        )
        return true
    }

    private func scheduleVisionPickerCheck(after delay: Duration) {
        deferred.schedule(.visionPicker, after: delay) { [weak self] in
            self?.lookForSharingPicker()
        }
    }

    /// The owed look. Opening takes a new window on the picker's
    /// layers, asked of each first (`SLSGetWindowLevel`), so a menu
    /// or a tooltip costs no list read; the list then names the
    /// owner, which no per-window read answers (#2531). A level not
    /// read is looked up in the list.
    private func lookForSharingPicker() {
        let mayBeOpen =
            vision.picker.isOpen
            || vision.picker.created.contains {
                vision.windowLevel($0.raw)
                    .map(Self.pickerLayers.contains) ?? true
            }
        guard mayBeOpen else {
            vision.picker.checkOwed = false
            vision.picker.created = []
            return
        }
        guard readVisionPicker() else { return }
        // The pill would lie over the button, with no haze to
        // explain (#2103 ruling 12).
        if vision.picker.isOpen { endVisionHold(restack: false) }
        updateVision(reassertOrder: true)
    }
}
