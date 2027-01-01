import Foundation
import KiwiDeskCore

/// A Windows-row pick through the one door that asks Core whether
/// it refuses (#2885 ▸ refusals shown in the row). Every key, click,
/// digit and VoiceOver action takes it, never `onPick` beside it.
extension JumpModel {
    /// Hands row `index` to the pick, or, where Core refuses it now,
    /// shows and swells its reason and keeps the panel open (Ruling
    /// 4, 7). A row the snapshot refused that now goes ahead reaches
    /// the verb, which stays the authority.
    func pick(_ index: Int, _ pick: JumpPick) {
        if index == list.moreIndex {
            return pick == .jump ? toggleMore() : onDeadKey()
        }
        if pick == .newWindow {
            pickNewWindow(at: index)
            return
        }
        if let app = list.appRow(index) {
            pickApp(index, app.app, pick)
            return
        }
        guard let entry = list.windowRow(index)?.entry else { return }
        guard holds(entry.target) else { return pickGone() }
        guard let spoken = refusalSpoken(entry, pick) else {
            onPick(entry, pick)
            return
        }
        appRefusal = nil
        refuse(index, spoken: spoken)
    }

    /// An Applications row (#3704): ↩ opens its app where Core lets
    /// it; Move here and Swap here have no window to act on, so their
    /// chords beep as a dead chord does (#2931 ▸ Ruling 4).
    private func pickApp(
        _ index: Int,
        _ app: JumpAppCandidate,
        _ pick: JumpPick
    ) {
        guard pick == .jump else {
            onDeadKey()
            return
        }
        if let block = openRefusal(app.bundleID) {
            appRefusal = block
            refuse(index, spoken: JumpAppText.refusedSpoken(app, block))
            return
        }
        onOpenApp(app.bundleID)
    }

    /// Shows and swells the refused row's reason, the panel kept
    /// open (Ruling 4, 7).
    func refuse(_ index: Int, spoken: String) {
        refusedRow = index
        // A key acts on the selection while the pointer may lift
        // another row: the refused row says why until let go.
        revealedRow = index
        noteRefusal(spoken)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            [weak self] in
            if self?.refusedRow == index { self?.refusedRow = nil }
        }
    }

    /// What VoiceOver hears where `pick` refuses `entry` now; nil
    /// where it goes ahead.
    func refusalSpoken(_ entry: JumpEntry, _ pick: JumpPick) -> String? {
        switch pick {
        case .jump:
            nil
        case .moveHere:
            moveRefusal(entry).map { JumpRowText.moveRefusedSpoken($0) }
        case .swapHere:
            swapRefusal(entry).map { JumpRowText.swapRefusedSpoken($0) }
        // `pick` hands ⌘↩ to `pickNewWindow(at:)` first.
        case .newWindow:
            nil
        }
    }
}
