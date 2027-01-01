import KiwiDeskCore
import SwiftUI

/// Shortcuts action groups mapped from census definitions
/// (`ShortcutsCensusRenderTests`, #678).

/// Family rows view displaying heading and navigation rows (#678).
struct KeybindingFamilyRows: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let key: SettingKey
    let expander: ShortcutsFamilyRows
    /// A heading separates a family from its SIBLINGS in a
    /// shared card; a family under its own section or drawer
    /// title has none to separate it from (#1125, #2655).
    var showsHeading = true
    @Environment(\.keybindingLayerName)
    private var layerName
    @Environment(\.systemShortcutState)
    private var systemShortcutState
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        let commands = renderedRows
        if !commands.isEmpty {
            if showsHeading,
                let heading = ShortcutsFamilyHeading.title(for: key)
            {
                Text(heading)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .dimsWhenDisabled()
                    .padding(.top, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            if let note = ShortcutGap.caption(
                for: commands.compactMap(\.unavailable)
            ) {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .dimsWhenDisabled()
            }
            ForEach(commands) { command in
                NavRow(
                    model: model,
                    bindings: $bindings,
                    command: command,
                    layer: layerName,
                    system: systemShortcutState
                )
                .equatable()
            }
            liveOnlyNotes(commands)
            if commands.contains(where: { $0.unavailable == .sideOff }) {
                KiwiHubSideOffNote(model: model)
                    .padding(.leading, SettingsMetrics.shortcutTextIndent)
            }
        }
    }

    /// Under a family carrying live-only Spaces (#1827): their
    /// shortcuts do not outlive them.
    @ViewBuilder private func liveOnlyNotes(
        _ commands: [NavCommand]
    ) -> some View {
        let kinds = commands.compactMap(\.liveOnly)
        if kinds.contains(.temporary) {
            note(
                L(
                    "shortcuts.temporary_space.note",
                    "A temporary Space's shortcuts go when the Space "
                        + "does. Add it to the profile in %1$@ to keep "
                        + "them.",
                    SettingsDestination.spaces.title
                )
            )
        }
        if kinds.contains(where: { $0 != .temporary }) {
            note(
                L(
                    "shortcuts.held_space.note",
                    "A held Space's shortcuts go when its hold ends."
                )
            )
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var renderedRows: [NavCommand] {
        model.markingOffSides(
            expander.renderedRows(for: key).filter { filter.shows($0.lua) }
        )
    }
}

/// Headings for shortcut census families (#188). The Track and
/// Desktop families carry none: their drawer or section title
/// says it (#1440, #2655).
@MainActor
enum ShortcutsFamilyHeading {
    static func title(for key: SettingKey) -> String? {
        switch key {
        case .shortcuts(.goToSpace):
            return L("shortcuts.go_to_space", "Go to Space")
        case .shortcuts(.moveToSpace):
            return L("shortcuts.move_to_space", "Move to Space")
        default:
            return nil
        }
    }
}

struct FocusGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        SettingsSection(SettingsCatalog.shortcuts.focusKeys) {
            ForEach(filter.shown(ShortcutsRowOrder.focusAtRest), id: \.id) {
                key in
                if key == .shortcuts(.spaceHistory) {
                    SpaceHistoryRow(model: model)
                } else if key == .shortcuts(.focusWrap) {
                    FocusWrapRow(model: model)
                } else {
                    KeybindingFamilyRows(
                        model: model,
                        bindings: $bindings,
                        key: key,
                        expander: expander
                    )
                }
            }
        }
    }
}

struct MoveWindowsGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        SettingsSection(
            SettingsCatalog.shortcuts.moveWindows
        ) {
            ForEach(
                filter.shown(ShortcutsRowOrder.moveWindowsAtRest),
                id: \.id
            ) { key in
                KeybindingFamilyRows(
                    model: model,
                    bindings: $bindings,
                    key: key,
                    expander: expander
                )
            }
            if filter.shows(
                anyOf: ShortcutsRowOrder.moveWindowsTrackFamilies
            ) {
                TrackShortcutsOffer(
                    model: model,
                    bindings: $bindings,
                    keys: ShortcutsRowOrder.moveWindowsTrackFamilies,
                    drawer: SettingsCatalog.shortcuts
                        .moveWindowsTracks,
                    expander: expander
                )
            }
        }
    }
}

/// Layout shortcut section (#453): the focused Space's next and
/// previous layout.
struct LayoutGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        SettingsSection(SettingsCatalog.shortcuts.layoutKeys) {
            // `ShortcutsRowOrder.layoutList`, drawn by its own views.
            if filter.shows(.shortcuts(.modeCycle)) {
                LayoutCycleRow(model: model)
            }
            if filter.shows(.shortcuts(.modeCue)) {
                LayoutCueRow(model: model)
            }
            ForEach(
                filter.shown(ShortcutsRowOrder.layoutAtRest),
                id: \.id
            ) {
                key in
                KeybindingFamilyRows(
                    model: model,
                    bindings: $bindings,
                    key: key,
                    expander: expander
                )
            }
        }
    }
}

/// Size & float shortcut section (#68, #56, #184).
struct SizeFloatGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        SettingsSection(
            SettingsCatalog.shortcuts.sizeFloat
        ) {
            ForEach(
                ShortcutsRowOrder.sizeAndFloatAtRest.filter(showsSizeFloat),
                id: \.id
            ) { key in
                sizeFloatRow(key)
            }
        }
    }

    /// The Tiling off block draws at its key's place while any of
    /// its rows is left.
    private func showsSizeFloat(_ key: SettingKey) -> Bool {
        key == .shortcuts(.toggleTiling)
            ? filter.shows(anyOf: TilingOffBlock.keys)
            : filter.shows(key)
    }

    /// A row of the card; a directional Maximize row is anchored
    /// for the Layout Defaults link and carries its share (#3062).
    @ViewBuilder private func sizeFloatRow(_ key: SettingKey) -> some View {
        let family = KeybindingFamilyRows(
            model: model,
            bindings: $bindings,
            key: key,
            expander: expander
        )
        switch key {
        case .shortcuts(.toggleTiling):
            TilingOffRows(model: model) { family }
        case .behaviour(.tilingStart),
            .behaviour(.tilingOffHidesBorders),
            .behaviour(.tilingOffHidesBars):
            // Drawn by `TilingOffRows` under its key.
            EmptyView()
        case .shortcuts(.maximizeHeight):
            VStack(alignment: .leading, spacing: 4) {
                family
                MaximizeShareCaption(axis: .height)
            }
            .searchAnchored(SettingsCatalog.shortcuts.maximizeHeightBinding)
        case .shortcuts(.maximizeWidth):
            VStack(alignment: .leading, spacing: 4) {
                family
                MaximizeShareCaption(axis: .width)
            }
            .searchAnchored(SettingsCatalog.shortcuts.maximizeWidthBinding)
        default:
            family
        }
    }
}

/// KiwiDesk's own chords, under a subheading of the app's name in
/// the Show & hide card, after KiwiHub (#1520, #602, #3184).
struct KiwiDeskKeyRows: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        // The in-card heading idiom, heading trait included.
        SettingsGroupHeading(
            title: L("app.name", "KiwiDesk"),
            followsGroup: true
        )
        ForEach(
            filter.shown(ShortcutsRowOrder.showHideKiwiDesk),
            id: \.id
        ) { key in
            anchored(key) {
                KeybindingFamilyRows(
                    model: model,
                    bindings: $bindings,
                    key: key,
                    expander: expander
                )
            }
        }
    }

    /// The family wrapped in ONE view carrying its catalog anchor
    /// (#277): a family emits several views, and an anchor on the
    /// bare family would mount one id per child.
    @ViewBuilder private func anchored<Family: View>(
        _ key: SettingKey,
        @ViewBuilder family: () -> Family
    ) -> some View {
        switch key {
        case .shortcuts(.openSettings):
            VStack(alignment: .leading, spacing: 8) { family() }
                .searchAnchored(
                    SettingsCatalog.shortcuts.openSettingsBinding
                )
        case .shortcuts(.spaceOverview):
            VStack(alignment: .leading, spacing: 8) { family() }
                .searchAnchored(
                    SettingsCatalog.shortcuts.spaceOverviewBinding
                )
        case .shortcuts(.lookPicker):
            VStack(alignment: .leading, spacing: 8) { family() }
                .searchAnchored(
                    SettingsCatalog.shortcuts.lookPickerBinding
                )
        default:
            let _ = assertionFailure(
                "unanchored KiwiDesk keys row: \(key.id)"
            )
            family()
        }
    }
}
