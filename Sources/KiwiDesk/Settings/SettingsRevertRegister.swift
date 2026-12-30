import KiwiDeskCore

/// Every census key's way back to the draft's baseline (#792): the
/// one register a diff row's revert reads, total over the keys that
/// name a model path (`SettingsRevertRegisterTests`). A writer is
/// written against its key's census id, which is its Swift path;
/// this file holds the masters and the config fields, `+Rules` the
/// rule families, whose reach goes with them (#1393).
@MainActor
enum SettingsRevertRegister {
    static let writers: [SettingKey: RevertWriter] =
        parts.reduce(into: [:]) { $0.merge($1) { a, _ in a } }

    /// The register's parts, whose keys never overlap
    /// (`SettingsRevertRegisterTests`).
    static let parts: [[SettingKey: RevertWriter]] = [
        bars, layout, appearance, behaviour, masters, config, rules,
    ]

    /// A master writes its followers (`SettingKey.masterWrites`).
    /// A bar's edge and its per-screen map go back as one pair,
    /// since the edge doors write them together (`ScreenEdged`):
    /// a pair the baseline held is never a pin the doors forbid.
    static let masters: [SettingKey: RevertWriter] = [
        .kiwishelf(.edge): .all([spaceBarEdge, appBarEdge, pocketEdge]),
        .kiwishelf(.visibility): .all([
            .leaf(\.settings.spaceBarStyle.visibility),
            .leaf(\.settings.spaceBarStyle.visibilityOverride),
            .leaf(\.settings.monocle.appBar.visibility),
            .leaf(\.settings.monocle.appBar.visibilityOverride),
            .leaf(\.settings.scrolling.appBar.visibility),
            .leaf(\.settings.scrolling.appBar.visibilityOverride),
            .leaf(\.settings.kiwishelf.pocketVisibility),
        ]),
        .kiwishelf(.spaceBarEdge): spaceBarEdge,
        .kiwishelf(.spaceBarScreenEdge): spaceBarEdge,
        .kiwishelf(.appBarEdge): appBarEdge,
        .kiwishelf(.appBarScreenEdge): appBarEdge,
        .kiwishelf(.spaceBarScreenVisibility): .leaf(
            \.settings.spaceBarStyle.visibilityOverride
        ),
        .kiwishelf(.monocleAppBarScreenVisibility): .leaf(
            \.settings.monocle.appBar.visibilityOverride
        ),
        .kiwishelf(.scrollingAppBarScreenVisibility): .leaf(
            \.settings.scrolling.appBar.visibilityOverride
        ),
        .colours(.liquidGlassMaster): .all([
            .leaf(\.settings.kiwishelf.liquidGlass),
            .leaf(\.settings.shortcutPanelLiquidGlass),
            .leaf(\.settings.dragLiquidGlass),
            .leaf(\.settings.stickyStyle.liquidGlass),
        ]),
    ]

    private static let spaceBarEdge = RevertWriter.all([
        .leaf(\.settings.spaceBarStyle.edge),
        .leaf(\.settings.spaceBarStyle.edgeOverride),
    ])
    private static let appBarEdge = RevertWriter.all([
        .leaf(\.settings.appBarStyle.edge),
        .leaf(\.settings.appBarStyle.edgeOverride),
    ])

    static let config: [SettingKey: RevertWriter] = [
        .appRules(.ignoreRules): .list(\.ignoreRules),
        .screens(.spacePins): .entry(\.spacePins, key: { SpaceID($0) }),
        .screens(.displayAreas): .entry(
            \.settings.displayAreas,
            key: { $0 }
        ),
        .profiles(.profileBindings): .entry(
            \.profileBindings,
            key: DesktopKey.init(stored:)
        ),
        .spaces(.spaceList): spaceList,
        .spaces(.spaceModes): .entry(\.spaceModes, key: { SpaceID($0) }),
        .spaces(.fallbackSpace): .leaf(\.fallbackSpace),
        .spaces(.lineups): RevertWriter(paths: ["config.lineups"]) {
            $0.revertLineup($1)
        },
    ]

    /// The Space list through its doors (#68), since a Space owns
    /// what is filed under it: an added Space leaves with all of
    /// it, a removed one returns as the baseline held it, and naming
    /// none — a reorder, a synced change — takes the baseline's list
    /// whole, and a lineup lets go of a Space that list lacks (#3821).
    private static let spaceList = RevertWriter(
        paths: ["config.spaces"]
    ) { model, instance in
        let clean = model.diffBaseline
        let renamed = model.replayedSpaces
        var config = model.config
        if let instance {
            let saved = SpaceID(instance)
            // A Space renamed and then removed is listed under its saved
            // name and returns under the other (#4435), which its rules
            // and shortcuts have; the rename then goes back as its own.
            let space =
                renamed[saved].flatMap {
                    config.spaces.contains($0) ? nil : $0
                } ?? saved
            if space != saved || clean.spaces.contains(space) {
                config.restoreSpace(
                    space,
                    from: model.baseline(restoring: space)
                )
            } else {
                config.removeSpace(space)
            }
            model.config = config
            if space != saved { model.renameSpace(from: space, to: saved) }
        } else {
            config.spaces = clean.spaces
            config.lineups = model.config.carrying(
                config.lineups,
                onto: config,
                // The list just taken has the other renames' new names.
                renamed: RenameLog(
                    model.draftLog.spaces.names.filter {
                        renamed[$0.key] == nil
                    }
                ).inverted,
                merged: []
            )
            model.config = config
        }
    }
}
