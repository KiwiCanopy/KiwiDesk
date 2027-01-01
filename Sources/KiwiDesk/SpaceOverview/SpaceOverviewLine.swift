import KiwiDeskCore

/// What the line at the bottom says (#4528): why a drop is refused,
/// the lineups while their keys are held, else the keys.
@MainActor
enum SpaceOverviewLine {
    /// A lineup's name is cut here.
    static let nameLimit = 18

    static func parts(
        _ model: SpaceOverviewModel
    ) -> [ShelfChipView.Part] {
        if let lift = model.lift {
            return lift.answer.refusal.map {
                [.text(DesktopsText.moveRefusal($0))]
            } ?? []
        }
        if let refusal = model.refusal { return [.text(refusal)] }
        if model.carry.isActive { return carrying(model) }
        guard model.query.isEmpty else { return [] }
        if model.showsLineups { return lineups(model) }
        var groups: [[ShelfChipView.Part]] = [
            [.text("↩"), .text(SpaceOverviewText.jump)]
        ]
        if let lineup = model.lineup {
            groups.append([
                .text("⌃⌘↩"),
                .text(SpaceOverviewText.jumpShowing(cut(lineup))),
            ])
        }
        if let id = model.selection?.window,
            model.selectedSpace?.window(id)?.info.block == nil
        {
            groups.append([.text(DesktopsText.pickUp)])
        }
        groups += [
            [.symbol("magnifyingglass"), .text(SpaceOverviewText.search)],
            [.text("⌘N")]
                + (model.doors.newSpaceSymbol().map { [.symbol($0)] } ?? [])
                + [.text(SpaceOverviewText.newSpace)],
            [.text("Esc"), .text(SpaceOverviewText.close)],
        ]
        return joined(groups)
    }

    /// How many are picked up, and the keys that work on them here.
    private static func carrying(
        _ model: SpaceOverviewModel
    ) -> [ShelfChipView.Part] {
        var words = [DesktopsText.moving(model.carry.ids.count)]
        if model.carryAnswer.landing != nil {
            words.append(DesktopsText.drop)
            if model.carrySwap != nil { words.append(SpaceOverviewText.swap) }
            words.append(DesktopsText.dropFollow)
        } else if model.carrySwap != nil {
            words.append(SpaceOverviewText.swap)
        }
        if let id = model.selection?.window,
            let window = model.selectedSpace?.window(id)
        {
            if model.carry.contains(id) {
                words.append(DesktopsText.putBack)
            } else if window.info.block == nil {
                words.append(DesktopsText.pickUp)
            }
        }
        words.append(
            model.query.isEmpty
                ? DesktopsText.cancel : SpaceOverviewText.clearSearch
        )
        return joined(words.map { [.text($0)] })
    }

    /// Beside the line, a press of its own.
    static var entry: [ShelfChipView.Part] {
        [.text("⌘P"), .text(SpaceOverviewText.showPreviews)]
    }

    private static func lineups(
        _ model: SpaceOverviewModel
    ) -> [ShelfChipView.Part] {
        var groups: [[ShelfChipView.Part]] = []
        if let lineup = model.lineup {
            groups.append([
                .text("↩"),
                .text(SpaceOverviewText.jumpShowing(cut(lineup))),
            ])
        }
        let choices = model.lineupChoices
        if choices.count > 5 {
            let keys = DesktopsText.choiceKeys(choices.map(\.number))
            groups.append([.text(DesktopsText.chooseLineup(keys))])
        } else {
            groups += choices.map {
                [.text("\($0.number)"), .text(cut($0.name))]
            }
        }
        return joined(groups)
    }

    private static func cut(_ name: String) -> String {
        name.count > nameLimit ? name.prefix(nameLimit - 1) + "…" : name
    }

    private static func joined(
        _ groups: [[ShelfChipView.Part]]
    ) -> [ShelfChipView.Part] {
        Array(groups.joined(separator: [.text("·")]))
    }
}
