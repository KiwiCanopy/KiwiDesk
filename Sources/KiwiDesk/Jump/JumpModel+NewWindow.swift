import Foundation
import KiwiDeskCore

/// ⌘↩ and ⌘-click (#3704): a new window of the picked app, asked of
/// Core at the press (#2885) like every other Windows pick.
extension JumpModel {
    /// ⌘↩: the selected row's app, else the strip's app on a tile
    /// with no row; dead on All with nothing selected.
    func pickNewWindow() {
        if let index = list.selection {
            pick(index, .newWindow)
        } else if let app = list.stripApp {
            openNewWindow(.process(app.pid), name: app.name, row: nil)
        } else {
            onDeadKey()
        }
    }

    /// ⌘↩ or ⌘-click on row `index`, a window row or an app row.
    func pickNewWindow(at index: Int) {
        if let app = list.appRow(index) {
            openNewWindow(
                .app(app.app.bundleID),
                name: app.app.name,
                row: index
            )
        } else if list.results.indices.contains(index) {
            let entry = list.results[index].entry
            openNewWindow(.process(entry.pid), name: entry.app, row: index)
        }
    }

    /// VoiceOver's Open New Window on strip tile `index`.
    func newWindow(tile index: Int) {
        guard index > 0, list.snapshot.apps.indices.contains(index - 1)
        else { return }
        touched = true
        let app = list.snapshot.apps[index - 1]
        openNewWindow(.process(app.pid), name: app.name, row: nil)
    }

    /// Opens through Core where it lets the press through; a refused
    /// one stays in the panel, its reason on `row` where it has one.
    private func openNewWindow(
        _ target: JumpNewWindowTarget,
        name: String,
        row: Int?
    ) {
        guard let block = newWindowRefusal(target) else {
            onNewWindow(target)
            return
        }
        appRefusal = block
        let spoken = JumpAppText.refusedSpoken(name, block)
        guard let row else {
            noteRefusal(spoken)
            return
        }
        refuse(row, spoken: spoken)
    }
}
