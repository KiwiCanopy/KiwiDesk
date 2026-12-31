import Foundation
import KiwiDeskCore

/// Builds `ShortcutsReference` from a live key layer (`KeybindingCatalog`).
///
/// Suppresses the key panel's openers from rows (`ShortcutsSelfRowTests`,
/// #602, #2246). Unrecognized shortcuts fall through to the Custom band.
@MainActor
enum ShortcutsReferenceBuilder {
    static func build(
        layer: KeyLayer,
        spaces: [SpaceID],
        spaceIcons: [SpaceID: String],
        desktops: [Int],
        landings: [Int: ScreenLabel] = [:],
        movesToDesktops: Bool = true,
        resizeStep: Int,
        layerNames: [String],
        layerIcons: [String: String] = [:],
        lenses: [String] = [],
        lineups: [Lineup] = [],
        newLineupGap: ShortcutGap? = nil,
        unread: [UnreadChord] = [],
        dropsOpeners: Bool = true
    ) -> ShortcutsReference {
        // Drop the key panel's openers from the working set
        // BEFORE any band builds, so the suppression holds by
        // construction: the panel's switch already prints each
        // side's chord (#2246). Scoped to callers entering HERE: the §2.1
        // split cost the band builders `private`, so a caller
        // invoking one directly would re-leak the seeded ⌃⌥K row
        // `ShortcutsSelfRowTests` pins — a band builder is
        // `build`'s to call. The key sequence hint panel has no
        // side switch, so it keeps an opener end key (#3695).
        var layer = layer
        if dropsOpeners {
            let openers = KeybindingCatalog.kiwiHubOpenerLuas
            layer.bindings.removeAll { openers.contains($0.lua) }
        }
        // A key sequence is no press row: its end keys are listed
        // under their action by path, its leader not at all (#1871).
        let sequences = layer.sequences
        layer.bindings = layer.pressBindings

        // Keyed by row identity (UUID), never `lua`: two bindings
        // can share a command's Lua with different combos (vim
        // keys + arrows). Keying by `lua` would consume the whole
        // command on the first match and drop the second from
        // every band — invisible, breaking "never drop a bound
        // shortcut". By id, the twin falls through to Custom.
        var consumed = Set<UUID>()

        func bound(_ lua: String) -> KeyBinding? {
            layer.bindings.first {
                $0.lua == lua && !$0.combo.isEmpty
            }
        }

        // Widened by the layer's own bindings, so a bound Desktop
        // row keeps its name instead of falling through to Custom
        // as raw Lua (the General band's #678 item 18 defect).
        // What the widening adds is exactly what is NOT attached,
        // so it is also the dim set.
        let offer = KeybindingCatalog.desktopOffer(
            live: desktops,
            bindings: layer.bindings,
            landings: landings,
            movable: movesToDesktops
        )
        let places = ShortcutFold.places(
            spaces: spaces,
            desktops: offer.desktops,
            resizeStep: resizeStep
        )

        // A recognised binding that names a group other than its
        // `band` leaves the band for it, before the band folds
        // (#2544 ▸ Ruling); an inactive or unavailable row keeps its
        // own section.
        var regrouped: [OwnRow] = []
        var listedEnds = Set<UUID>()
        func rows(
            _ commands: [NavCommand],
            band: ShortcutGroup?,
            regroups: Bool
        ) -> [ShortcutRow] {
            commands.flatMap { cmd in
                pathRows(cmd, band: band, regroups: regroups)
            }
        }
        // The end keys running `cmd`, after its own row.
        func pathRows(
            _ cmd: NavCommand,
            band: ShortcutGroup?,
            regroups: Bool
        ) -> [ShortcutRow] {
            let own = row(cmd, band: band, regroups: regroups)
            let paths = SequencePathWords.endKeys(
                running: cmd,
                in: sequences
            )
            .map { end in
                listedEnds.insert(end.binding.id)
                return sequencePathRow(
                    end,
                    names: pathNames(of: end, in: sequences),
                    label: cmd.resolvedLabel,
                    icon: icon(for: cmd),
                    gap: cmd.unavailable
                )
            }
            return (own.map { [$0] } ?? []) + paths
        }
        func row(
            _ cmd: NavCommand,
            band: ShortcutGroup?,
            regroups: Bool
        ) -> ShortcutRow? {
            guard let binding = bound(cmd.lua) else {
                return nil
            }
            consumed.insert(binding.id)
            let combo = glyphs(binding.combo)
            // A field the binding sets wins; one it leaves empty
            // keeps the built-in name or symbol (#2544).
            var row = ShortcutRow(
                id: cmd.lua,
                label: binding.desc.isEmpty
                    ? cmd.resolvedLabel : binding.desc,
                combo: combo,
                icon: binding.meta.usableSymbol.map(ShortcutGlyph.symbol)
                    ?? icon(for: cmd),
                gap: cmd.unavailable,
                detail: cmd.detail?(),
                fold: ShortcutFold.tag(
                    for: cmd,
                    at: places[cmd.lua],
                    combo: KeyCombo.parse(binding.combo),
                    rendered: combo
                )
            )
            row.ownApp = cmd.lua == KeybindingCatalog.openSettings.lua
            row.pocketMark = [
                KeybindingCatalog.pocket.lua,
                KeybindingCatalog.pocketWindow.lua,
                KeybindingCatalog.pocketList.lua,
            ].contains(cmd.lua)
            guard regroups, cmd.unavailable == nil else { return row }
            switch ShortcutGroup.filing(binding.group) {
            case .none:
                return row
            case .builtIn(let group) where group == band:
                return row
            case .builtIn(let group):
                regrouped.append(OwnRow(row: row, group: group.rawValue))
                return nil
            case .own(let name):
                regrouped.append(OwnRow(row: row, group: name))
                return nil
            }
        }

        var controls = buildControls(
            activeLayer: layer.name,
            spaces: spaces,
            spaceIcons: spaceIcons,
            desktops: offer,
            resizeStep: resizeStep,
            layerNames: layerNames,
            layerIcons: layerIcons,
            lenses: lenses,
            lineups: lineups,
            newLineupGap: newLineupGap,
            rows: { rows($0, band: $1, regroups: true) }
        )
        filingPocketApps(
            buildPocketAppRows(layer, consumed: &consumed),
            controls: &controls,
            regrouped: &regrouped
        )
        // Inactive orphans built before Apps/Custom (#820).
        let inactive = buildInactive(
            layer,
            spaces: spaces,
            layers: layerNames,
            lineups: lineups.map(\.name),
            spaceIcons: spaceIcons,
            rows: { rows($0, band: nil, regroups: false) }
        )
        // KiwiDesk's own app row leads Apps, as the editor's Open
        // applications ▸ KiwiDesk does (#1520, #2246); without it a
        // bound Open Settings fell through to Custom as raw Lua
        // (#678 item 18). The look picker, KiwiDesk's other own
        // surface, sits beside it (#3038), and the Space overview
        // (#4528).
        let apps =
            rows(
                [
                    KeybindingCatalog.openSettings,
                    KeybindingCatalog.showSpaceOverview,
                    KeybindingCatalog.showLookPicker,
                ],
                band: .apps,
                regroups: true
            )
            + buildApps(layer, consumed: &consumed)
        let filed = file(
            regrouped + buildCustom(layer, consumed: consumed)
                + customSequenceRows(sequences, listed: listedEnds)
                + buildUnread(unread),
            controls: controls,
            apps: apps
        )

        // A key that does nothing on this Mac right now leaves
        // its group, so the groups list only keys that work.
        let unavailable = filed.controls.flatMap(\.rows)
            .filter(\.unavailable)
        let working = filed.controls.compactMap { group -> ShortcutSubgroup? in
            var group = group
            group.rows = group.rows.filter { !$0.unavailable }
            return group.rows.isEmpty ? nil : group
        }

        return ShortcutsReference(
            layerName: layer.name,
            controls: working,
            inactive: inactive,
            unavailable: unavailable,
            apps: filed.apps,
            groups: filed.groups,
            custom: filed.custom
        )
    }
}
