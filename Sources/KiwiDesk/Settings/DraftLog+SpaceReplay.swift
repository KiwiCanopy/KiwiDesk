import KiwiDeskCore

/// The draft's Space renames made on its baseline (#4435): a rename is
/// one row, and every other row and ↺ reads the baseline under the
/// draft's names.
extension DraftLog {
    /// The renames the replay takes, saved name → drafted name. One of a
    /// Space the draft deleted counts too, so what still names it lists
    /// nowhere, until a new Space takes the saved name. One onto a
    /// saved Space's name is no rename to the Save either.
    func replayedSpaces(
        from clean: GuiConfig,
        to draft: GuiConfig
    ) -> [SpaceID: SpaceID] {
        let names = spaces.names
        guard !names.isEmpty else { return [:] }
        let drafted = Set(draft.spaces)
        let renamed = Set(names.values)
        return PageRenames.replayable(
            names.filter { stored, name in
                drafted.contains(name) || !drafted.contains(stored)
                    || renamed.contains(stored)
            },
            among: Set(clean.spaces)
        )
    }

    /// `clean` under the names `draft` gives its Spaces.
    func replayed(_ clean: GuiConfig, onto draft: GuiConfig) -> GuiConfig {
        let names = replayedSpaces(from: clean, to: draft)
        guard !names.isEmpty else { return clean }
        let all = PageRenames(spaces: names)
        let whole = clean.replaying(
            all,
            rules: renames.spacesSinceLanding.map { PageRenames(spaces: $0) }
                ?? all
        )
        // A deleted Space is listed under its saved name, unless another
        // has it now. Only what the deletion leaves on the page, its
        // rules, shortcuts and gestures, still has the new one.
        let drafted = Set(draft.spaces)
        let taken = Set(names.values)
        let kept = names.filter { stored, name in
            drafted.contains(name) || taken.contains(stored)
        }
        guard kept.count < names.count else { return whole }
        var page = clean.replaying(PageRenames(spaces: kept))
        page.appRules = whole.appRules
        page.titledAppRules = whole.titledAppRules
        page.layers = whole.layers
        page.gesture = whole.gesture
        return page
    }
}
