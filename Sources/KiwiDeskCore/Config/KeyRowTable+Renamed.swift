import Foundation

/// What a rename on the page does to the rows that name the Space or
/// the lineup (#4441, #4442).
extension KeyPageEdit {
    /// `standard` for a row the rename rewrote: neither a profile that
    /// keeps the old name nor one that has a row for the new one gets
    /// it.
    func renamed(_ standard: RuleReach, _ linked: KeyPageLink.Row)
        -> RuleReach
    {
        guard let keeping = keeping(linked) else { return standard }
        let reach = page.renames.narrowed(standard, by: keeping)
        guard case .listed(let members) = reach else { return reach }
        return .listed(
            members.filter { $0 == editing || !hasAction(of: linked, $0) }
        )
    }

    /// A row that left the page as the rename put another on its action
    /// leaves this page alone while another profile has either name.
    func renamedAway(_ gone: KeyPageLink.Gone) -> RuleRemoval? {
        page.renames.isHeld(gone.row.binding) ? .here : nil
    }

    /// A profile with its own key for the new name leaves the shared
    /// row out: one key for one action.
    mutating func settleRenamed() {
        for (at, id) in written {
            let linked = link.rows[at]
            guard keeping(linked) != nil else { continue }
            for profile in table.profiles where profile != editing {
                let isPicked = reached(at).contains(profile)
                guard !isPicked, hasAction(of: linked, profile) else {
                    continue
                }
                table.marks[profile, default: []].insert(id)
            }
        }
    }

    /// A Lua binding without a key takes no key from anyone, and no file
    /// can leave it out: it keeps its usual reach. A further key of an
    /// action the profile had follows the action's other one.
    private func keeping(_ linked: KeyPageLink.Row) -> Set<String>? {
        let had = { (row: KeyRow) in
            before.rows(for: editing).contains { Self.isSame($0, row) }
        }
        guard
            let was = linked.ref.flatMap(before.row)
                ?? (had(linked.asked) ? linked.asked : nil),
            !was.binding.combo.isEmpty || !linked.row.binding.combo.isEmpty
        else { return nil }
        return page.renames.keeping(was.binding, as: linked.row.binding)
    }

    /// Whether `profile` ran the action of `linked` already, on another
    /// chord, shared or its own, which this Save leaves it.
    private func hasAction(of linked: KeyPageLink.Row, _ profile: String)
        -> Bool
    {
        func ids(_ rows: [KeyRow]) -> Set<UUID> {
            Set(
                rows.filter {
                    Self.isSame($0, linked.row) && !$0.binding.combo.isEmpty
                        && !$0.sharesChord(with: linked.row)
                }.map(\.id)
            )
        }
        // Asked ahead of the writes too, so a row about to be renamed for
        // the profile is told by its page row.
        let had = before.rows(for: profile).filter { row in
            !link.rows.contains {
                guard let was = $0.ref.flatMap(before.row), was.runsAs(row)
                else { return false }
                return keeping($0)?.contains(profile) == false
            }
        }
        return !ids(had).isDisjoint(with: ids(table.rows(for: profile)))
    }
}
