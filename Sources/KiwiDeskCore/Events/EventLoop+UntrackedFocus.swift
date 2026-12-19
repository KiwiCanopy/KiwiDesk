import ApplicationServices
import Foundation

/// The untracked-focus classification the two report channels
/// share (#21/#244): a focus report for a window tracking
/// ignored either arms the ignored-panel distrust or is
/// dropped on the floor — and WHICH of the two happened is
/// exactly what the #951 capture must show, so both outcomes
/// narrate through `onLog`.
extension EventLoop {
    func classifyUntrackedFocus(
        id: WindowID,
        pid: pid_t,
        bundleID: String?,
        isAccessory: Bool,
        element: AXUIElement?,
        channel: String
    ) {
        // The gate's own #2072 escape: a buttoned window it is
        // about to admit is no panel. An activation carries no
        // element and reads as one, Ghostty's config window too; a
        // regular app's dialog (#4082) is flagged on focus alone.
        let layer = FloatDetection.windowLayer(of: id) ?? 0
        let dialog =
            element.map {
                FloatDetection.isRaisedSystemDialog(
                    layer: layer,
                    subrole: AXHelper.subrole(of: $0)
                )
            } == true
        let button =
            element.map {
                FloatDetection.needsTitlebarButton(
                    layer: layer,
                    isAccessory: isAccessory,
                    bundleID: bundleID,
                    systemDialog: dialog
                ) && Self.readsTitlebarButton($0, id: id)
            } == true
        if FloatDetection.isBuiltInIgnoredPanel(
            bundleID: bundleID,
            layer: layer,
            isAccessory: isAccessory,
            systemDialog: dialog,
            titlebarButton: button
        ) {
            onLog(
                "\(channel): untracked w\(id.raw) "
                    + "(\(bundleID ?? "?")) "
                    + "flagged ignored panel"
            )
            onIgnoredPanelFocus(pid, bundleID)
        } else if let element,
            let parent = sheetParent(of: element, pid: pid)
        {
            onLog(
                "\(channel): untracked w\(id.raw) "
                    + "(\(bundleID ?? "?")) is a sheet "
                    + "over w\(parent.raw)"
            )
            sheetFocus.onParent(parent)
        } else {
            // In NEITHER class: no #244 distrust arms, so the
            // app's dismissal re-report will be honored.
            onLog(
                "\(channel): untracked w\(id.raw) "
                    + "(\(bundleID ?? "?")) "
                    + "dropped, no panel flag"
            )
        }
    }
}
