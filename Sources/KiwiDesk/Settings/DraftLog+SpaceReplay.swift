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

    /// `names`, from the baseline's Spaces, as the renames of the rule
    /// files' names: the landed ones with what came since.
    func fromFiles(_ names: [SpaceID: SpaceID]) -> [SpaceID: SpaceID] {
        let landed = landedSpaces.mapValues { names[$0] ?? $0 }
        let known = Set(landedSpaces.values)
        return landed.merging(names.filter { !known.contains($0.key) }) {
            file,
            _ in file
        }
    }

    /// `page`, whose rules have the files' names, with them under the
    /// Space names that landed (#4485).
    func underLandedNames(_ page: GuiConfig) -> GuiConfig {
        guard !landedSpaces.isEmpty else { return page }
        var files = page
        let gone = Set(landedSpaces.values)
        files.spaces = Set(page.spaces.filter { !gone.contains($0) })
            .union(landedSpaces.keys).sorted { $0.raw < $1.raw }
        files = files.replaying(PageRenames(spaces: landedSpaces))
        var page = page
        page.layers = files.layers
        // Rules that landed since have the page's names already.
        guard renames.spacesSinceLanding == nil else { return page }
        page.appRules = files.appRules
        page.titledAppRules = files.titledAppRules
        page.gesture = files.gesture
        return page
    }

    /// `clean` under the names `draft` gives its Spaces.
    func replayed(_ clean: GuiConfig, onto draft: GuiConfig) -> GuiConfig {
        let names = replayedSpaces(from: clean, to: draft)
        let clean = underLandedNames(clean)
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
