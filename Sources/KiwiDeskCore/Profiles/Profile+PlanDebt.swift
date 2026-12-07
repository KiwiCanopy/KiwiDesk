import Foundation

/// The #3805 upgrade crossing's debt on a profile: the screen counts
/// it knew under the numbered plan, and the Main list that plan's
/// crossing reads. A count's debt ends in the pin-store doors
/// (`storePins`, `takePins`, `forgetArrangement`), and the Main list
/// goes with the last one (profiles.md ▸ the frozen plan survives one
/// release). The next minor deletes this file.
extension Profile {
    /// Whether the crossing is still owed at `count` screens.
    public func owesPlan(count: Int) -> Bool {
        planOwed?.contains(count) ?? false
    }

    /// `owed` and `main` as stored: nil both where nothing is owed,
    /// so a crossed profile writes neither key.
    static func planDebt(
        owed: Set<Int>,
        main: [SpaceID]
    ) -> ([Int]?, [SpaceID]?) {
        guard !owed.isEmpty else { return (nil, nil) }
        return (owed.sorted(), main.sorted { $0.raw < $1.raw })
    }

    /// Ends the debt at `count`; the Main list leaves with the last.
    mutating func endPlanDebt(count: Int) {
        guard owesPlan(count: count) else { return }
        (planOwed, planMainSpaces) = Self.planDebt(
            owed: Set(planOwed ?? []).subtracting([count]),
            main: planMainSpaces ?? []
        )
    }

    /// Renames a Space in the Main list (#3644's rename carry).
    mutating func renamePlanMain(_ renamed: [SpaceID: SpaceID]) {
        planMainSpaces = planMainSpaces?.map { renamed[$0] ?? $0 }
    }

    /// Drops `space` from the Main list: a Space the profile lost.
    mutating func dropPlanMain(_ space: SpaceID) {
        planMainSpaces?.removeAll { $0 == space }
    }

    /// The debt as the crossing reads it.
    public var planDebt: PlanDebt {
        PlanDebt(
            owed: Set(planOwed ?? []),
            mains: Set(planMainSpaces ?? []),
            spaces: orderedSpaces
        )
    }
}

/// What the #3805 crossing reads of a profile: which counts it owes,
/// its Main list and its Spaces. A value, so the live profile's
/// adoption state carries it beside its pins (`ActiveProfile`).
public struct PlanDebt: Equatable, Sendable {
    let owed: Set<Int>
    let mains: Set<SpaceID>
    let spaces: [SpaceID]

    static let none = PlanDebt(owed: [], mains: [], spaces: [])

    /// `view`, the pins at `order`'s count, as the crossing leaves
    /// them where that count is owed: a Main-list Space unpinned, a
    /// pinned one kept, any other Space pinned to the screen the frozen
    /// plan gives it on `displays`, unless that is the main screen,
    /// which it then follows. `view` as it is where nothing is owed.
    public func crossing(
        _ view: [SpaceID: ScreenSlotKey],
        in order: ScreenOrder,
        displays: [Display],
        mainID: DisplayID?
    ) -> [SpaceID: ScreenSlotKey] {
        guard owed.contains(order.count), !displays.isEmpty else {
            return view
        }
        let plan = SpacePlacement.numberedPlan(
            displays: displays,
            mainID: mainID
        )
        let main =
            displays.first { $0.id == mainID }?.id
            ?? PositionalDisplays.ordered(displays, mainID: mainID)[0].id
        var crossed = view
        for space in spaces {
            if mains.contains(space) {
                crossed[space] = nil
                continue
            }
            guard crossed[space] == nil,
                let planned = plan[space], planned != main,
                let screen = displays.first(where: { $0.id == planned }),
                let number = order.number(of: screen.fingerprint)
            else { continue }
            crossed[space] = order.key(number: number)
        }
        return crossed
    }
}
