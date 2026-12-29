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

    private func keeping(_ linked: KeyPageLink.Row) -> Set<String>? {
        linked.ref.flatMap(before.row).flatMap {
            page.renames.keeping($0.binding, as: linked.row.binding)
        }
    }

    /// Whether `profile` ran the action of `linked` already, on a chord
    /// of its own.
    private func hasAction(of linked: KeyPageLink.Row, _ profile: String)
        -> Bool
    {
        (before.own[profile] ?? []).contains {
            Self.isSame($0, linked.row) && !$0.binding.combo.isEmpty
                && !$0.sharesChord(with: linked.row)
        }
    }
}
