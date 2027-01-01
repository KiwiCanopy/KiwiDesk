import AppKit
import KiwiDeskCore

/// One list row's drawn value: a window row, an Applications row or
/// the line of More windows.
enum JumpRowDrawing: Equatable {
    case window(JumpRowDrawn)
    case app(JumpAppRowDrawn)
    case more(JumpMoreRowDrawn)
}

extension JumpModel {
    /// Each list row's drawn value, in list order: what the list
    /// mounts, and what `JumpRowRenderCountTests` compares across
    /// one input change (#4016).
    func drawnRows() -> [JumpRowDrawing] {
        let acted = JumpHover.actedRow(
            hover: hover,
            selection: list.selection
        )
        let here = JumpRowText.here(of: list.snapshot)
        let open = list.isMoreOpen
        return list.rows.enumerated().map { index, row in
            switch row {
            case .app(let app):
                return .app(appRowDrawn(index, app, acted: acted))
            case .more:
                return .more(
                    JumpMoreRowDrawn(
                        count: list.moreCount,
                        isOpen: open,
                        isSelected: index == list.selection,
                        isLifted: lifts(index)
                    )
                )
            case .window(let match):
                return .window(
                    rowFacts(index, match, here: here, acted: acted).drawn
                )
            }
        }
    }

    func rowFacts(
        _ index: Int,
        _ match: JumpSearch.Match,
        here: JumpRowText.Place?,
        acted: Int?
    ) -> JumpRowFacts {
        let entry = match.entry
        // A trade inside one Space, or with a window not here, has
        // no route to here to draw.
        let snapshot = list.snapshot
        let trades =
            entry.swapsHere && snapshot.swapsInHere
            && entry.space != snapshot.here
        return JumpRowFacts(
            match: match,
            icon: icons[entry.pid],
            inMore: list.isInMore(entry),
            isSelected: index == list.selection,
            isLifted: lifts(index),
            ownsShift: index == acted,
            ownsOption: index == acted,
            number: number(ofRow: index),
            namesNewWindow: index == acted && namesNewWindow(entry.pid),
            shiftHeld: shiftHeld,
            optionHeld: optionHeld,
            wayHere: entry.movesHere && here != nil ? here : nil,
            waySwap: trades ? here : nil,
            refusal: rowRefusal(index, entry),
            pulsing: refusedRow == index,
            stays: acts.stuck(on: JumpActTarget(entry))
                .map(JumpActText.stays),
            revealed: revealedRow == index
        )
    }

    private func appRowDrawn(
        _ index: Int,
        _ app: JumpAppMatch,
        acted: Int?
    ) -> JumpAppRowDrawn {
        // No window to move or swap, so no other chord acts (#3704).
        let opens = input.number(on: .windows) == .quick(0, moveHere: false)
        return JumpAppRowDrawn(
            match: app,
            icon: AppIconCache.shared.icon(forBundleID: app.app.bundleID),
            isSelected: index == list.selection,
            isLifted: lifts(index),
            digit: opens
                ? number(ofRow: index).map {
                    JumpRowView.digitChord($0, false, false)
                } : nil,
            namesNewWindow: index == acted && namesNewWindow(nil),
            refusal: revealedRow == index
                ? acts.refusal.map(JumpActText.refused)
                    ?? appRefusal.map(JumpAppText.refused) : nil,
            pulsing: refusedRow == index,
            stays: acts.stuck(on: .app(app.app.bundleID))
                .map(JumpActText.stays)
        )
    }

    /// The row's ⌘ number, nil where the held keys make its digit no
    /// pick (#4274) or a shortcut takes it (#4269): its digit, its
    /// route and its reason go together.
    private func number(ofRow index: Int) -> Int? {
        guard input.number(on: .windows) != nil else { return nil }
        return layerKeys.shown(
            JumpList.number(ofRow: list.place(ofRow: index)),
            under: pressedModifiers
        )
    }

    private func lifts(_ index: Int) -> Bool {
        JumpHover.lifts(
            .row(index),
            hover: hover,
            selected: index == list.selection,
            clickable: true
        )
    }

    private func rowRefusal(_ index: Int, _ entry: JumpEntry)
        -> JumpRowRefusal
    {
        var refusal = JumpRowRefusal(entry: entry)
        if revealedRow == index {
            refusal.newWindow = appRefusal.map(JumpAppText.refused)
            refusal.act = acts.refusal.map(JumpActText.refused)
        }
        return refusal
    }
}
