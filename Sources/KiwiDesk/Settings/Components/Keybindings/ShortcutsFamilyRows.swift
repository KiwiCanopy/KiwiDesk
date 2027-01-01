import KiwiDeskCore

/// Expands a keybinding family into renderable command rows
/// (#678 Phase 3). The switch is exhaustive over `ShortcutsKey`
/// on purpose: a census family without an expansion fails to
/// compile. `nil` means "not a NavRow list" (a bespoke container),
/// never "unhandled" — WHICH families may answer nil is enumerated
/// in `ShortcutsCensusRenderTests`, not counted here.
@MainActor
struct ShortcutsFamilyRows {
    /// Active spaces for per-space family expansion.
    let spaces: [SpaceID]
    /// Space recognition icons.
    let icons: [SpaceID: String]
    /// The live Spaces the profile does not hold (#1827), drawn
    /// after `spaces` in the per-Space families: temporary, then
    /// held.
    var liveOnly: [LiveOnlySpace] = []
    /// Desktop availability offer (`KiwiCore.bindableDesktops(in:)`,
    /// `KeybindingCatalog.desktopOffer`).
    let desktops: KeybindingCatalog.DesktopOffer
    /// Configurable resize step in points (#58).
    let resizeStep: Int
    /// Available layer names and active editing layer.
    let layerNames: [String]
    /// Each layer's icon by name, which its switch row wears
    /// (#3267); a layer with none is absent.
    var layerIcons: [String: String] = [:]
    let currentLayer: String
    /// The lenses to draw a row for (`KeybindingCatalog.lensOffer`,
    /// #2103 ruling 42).
    var lenses: [String] = []
    /// The lineups to draw a row for, each with its icon (#3821).
    var lineups: [String] = []
    var lineupIcons: [String: String] = [:]
    /// `KeybindingCatalog.offersLineupSteps`.
    var lineupSteps = false
    /// `KeybindingCatalog.boundLineupMoves` (#4472).
    var lineupMoves: Set<String> = []
    /// Why the screens can show no new lineup now (#4234).
    var newLineupGap: ShortcutGap? = nil

    func rows(for key: SettingKey) -> [NavCommand]? {
        guard case .shortcuts(let family) = key else {
            // Only `ShortcutsKey` carries keybinding rows; a
            // key from another area is drawn by its own card.
            return nil
        }
        return rows(for: family)
    }

    private func rows(for family: ShortcutsKey) -> [NavCommand]? {
        switch family {
        case .focusDir:
            return KeybindingCatalog.focusDirections
        case .screenLast:
            return [KeybindingCatalog.screenLastRow]
        case .spaceStep:
            return KeybindingCatalog.spaceStepRows
        case .newSpace:
            return [KeybindingCatalog.newSpaceRow]
        case .temporarySpace:
            return [KeybindingCatalog.temporarySpaceRow]
        case .lineupStep:
            return lineupSteps ? KeybindingCatalog.lineupStepRows : []
        case .showLineup:
            return lineups.map {
                KeybindingCatalog.showLineup($0, icon: lineupIcons[$0])
            }
        case .newLineup:
            return [KeybindingCatalog.newLineup(gap: newLineupGap)]
        case .spaceHistoryStep:
            return KeybindingCatalog.spaceHistoryRows
        case .spaceLast:
            return [KeybindingCatalog.spaceLastRow]
        case .goToSpace:
            return perSpace(KeybindingCatalog.goToSpace)
        case .swapDir:
            return KeybindingCatalog.swapDirections
        case .screenMove:
            return KeybindingCatalog.screenMoveRows
        case .moveWindowToTrack:
            return KeybindingCatalog.moveToTrackRows
        case .swapWithTrack:
            return KeybindingCatalog.trackSwapRows
        case .moveToSpace:
            return perSpace(KeybindingCatalog.moveToSpaceRows)
        case .moveToSpaceFollow:
            return perSpace(KeybindingCatalog.moveToSpaceFollowRows)
        case .moveToSpaceLineup:
            return perSpace(KeybindingCatalog.moveToSpaceLineupRows)
                .filter { lineupMoves.contains($0.lua) }
        case .focusDesktop:
            return KeybindingCatalog.goToDesktop(
                desktops.desktops,
                absent: desktops.absent,
                landings: desktops.landings
            )
        case .moveToDesktop:
            return moves(KeybindingCatalog.moveToDesktopRows)
        case .moveToDesktopFollow:
            return moves(KeybindingCatalog.moveToDesktopFollowRows)
        case .layoutCycle:
            return KeybindingCatalog.layoutCycleRows
        case .viewPicker:
            return [KeybindingCatalog.showLayoutPicker]
        case .desktopOverview:
            return [KeybindingCatalog.showDesktopOverview]
        case .clipboardHistory:
            return [KeybindingCatalog.showClipboardHistory]
        case .jumpToWindow:
            return [KeybindingCatalog.jumpToWindow]
        case .jumpToLastApp:
            return [KeybindingCatalog.jumpToLastApp]
        case .toggleKiwiVision:
            return [KeybindingCatalog.toggleKiwiVision]
        case .toggleSpaceBar:
            return [KeybindingCatalog.toggleSpaceBar]
        case .toggleAppBar:
            return [KeybindingCatalog.toggleAppBar]
        case .toggleLens:
            return lenses.map(KeybindingCatalog.toggleLens)
        case .growWidth:
            return [resizeRow(.growWidth)]
        case .shrinkWidth:
            return [resizeRow(.shrinkWidth)]
        case .growHeight:
            return [resizeRow(.growHeight)]
        case .shrinkHeight:
            return [resizeRow(.shrinkHeight)]
        case .resetSizes:
            return [KeybindingCatalog.resetSizes]
        case .undoLayout:
            return [KeybindingCatalog.undoLayout]
        case .redoLayout:
            return [KeybindingCatalog.redoLayout]
        case .maximize:
            return [KeybindingCatalog.maximize]
        case .maximizeHeight:
            return [KeybindingCatalog.maximizeHeight]
        case .maximizeWidth:
            return [KeybindingCatalog.maximizeWidth]
        case .toggleFloating:
            return [KeybindingCatalog.toggleFloating]
        case .toggleTiling:
            return [KeybindingCatalog.toggleTiling]
        case .toggleSticky:
            return [KeybindingCatalog.toggleSticky]
        case .pocket:
            return [KeybindingCatalog.pocket]
        case .pocketWindow:
            return [KeybindingCatalog.pocketWindow]
        case .pocketList:
            return [KeybindingCatalog.pocketList]
        case .showShortcuts:
            return [KeybindingCatalog.showShortcuts]
        case .openSettings:
            return [KeybindingCatalog.openSettings]
        case .lookPicker:
            return [KeybindingCatalog.showLookPicker]
        case .spaceOverview:
            return [KeybindingCatalog.showSpaceOverview]
        case .switchToLayer:
            return
                layerNames
                .filter { $0 != currentLayer }
                .map {
                    KeybindingCatalog.switchLayerCommand(
                        $0,
                        icon: layerIcons[$0]
                    )
                }
        case .layers, .layersIcon, .layersReach, .openApplications,
            .pocketApps,
            .advanced,
            .restoreDefaults, .scrollLongSwipes,
            .scrollStepLength, .scrollNaturalTrackpad,
            .scrollNaturalMouse, .gestureBindings, .spaceHistory,
            .focusWrap, .modeCycle, .modeCue, .desktopCue, .hyperKey,
            .shortcutBase, .kiwiHubNavigationKeys, .kiwiHubWindowRules,
            .kiwiHubSides,
            .modifierSides:
            return nil
        }
    }

    /// Every Desktop's move for one verb, whose commands `make` builds.
    /// The page and KiwiHub draw `KeybindingCatalog.offeredMoves`; the
    /// action pickers read this and drop what this macOS cannot run
    /// (#4233, `ShortcutGap.hidesFromPickers`).
    private func moves(
        _ make: ([Int], Set<Int>, [Int: ScreenLabel], Bool) -> [NavCommand]
    ) -> [NavCommand] {
        make(
            desktops.desktops,
            desktops.absent,
            desktops.landings,
            desktops.canMove
        )
    }

    /// A per-Space family over the profile's Spaces, then the
    /// live-only ones wearing their chip.
    private func perSpace(
        _ make: ([SpaceID], [SpaceID: String]) -> [NavCommand]
    ) -> [NavCommand] {
        let extra = liveOnly.shortcutOrder.filter {
            !spaces.contains($0.id)
        }
        var icons = icons
        for space in extra {
            if let icon = space.icon { icons[space.id] = icon }
        }
        var rows = make(spaces + extra.map(\.id), icons)
        for (offset, space) in extra.enumerated() {
            rows[spaces.count + offset].liveOnly = space.kind
        }
        return rows
    }

    /// Every Space a per-Space binding can reach now: the
    /// profile's and the live-only ones (#1827).
    var liveSpaces: [SpaceID] { liveOnly.shortcutSpaces(after: spaces) }

    private func resizeRow(
        _ row: KeybindingCatalog.ResizeRow
    ) -> NavCommand {
        KeybindingCatalog.resizeRow(row, step: resizeStep)
    }

    /// Evaluates rendered rows accounting for interleaved shortcut runs
    /// (`ShortcutsRowOrder`).
    func renderedRows(for key: SettingKey) -> [NavCommand] {
        if ShortcutsRowOrder.isInterleavedFollower(key) {
            return []
        }
        guard
            let run = ShortcutsRowOrder.interleavedRun(
                startingAt: key
            )
        else { return rows(for: key) ?? [] }
        // The moves draw per bound command, so their columns differ
        // in length (#4233).
        if key == .shortcuts(.moveToDesktop) {
            return KeybindingCatalog.offeredMoves(desktops)
        }
        let columns = run.map { rows(for: $0) ?? [] }
        // Ragged columns cannot happen — every other run's families
        // expand over the same instance list — but truncating to
        // the shortest beats trapping on a subscript if one does.
        let depth = columns.map(\.count).min() ?? 0
        return (0..<depth).flatMap { row in
            columns.map { $0[row] }
        }
    }
}
