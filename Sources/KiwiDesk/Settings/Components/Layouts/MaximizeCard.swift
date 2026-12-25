import KiwiDeskCore
import SwiftUI

/// Layout Defaults' Maximize card (#3062, amendment 2026-11-08): for
/// each shape of screen, the share each directional Maximize takes
/// of its other axis and where it grows from. The shapes of the
/// connected screens show; the rest wait in a drawer. Under them,
/// whether a new Maximize follows focus (#3280) and what it shows at
/// the screen's edge, then the two shortcuts. The table and the
/// focus row never grey: the verb reads them from Lua and the CLI too.
struct MaximizeCard: View {
    @ObservedObject var model: SettingsModel
    @State private var columns = MaximizeColumns()

    private var controls: LayoutDefaultsControls {
        SettingsCatalog.layoutDefaults
    }

    /// The connected screens, by shape.
    private var screens: [ScreenShape: [Display]] {
        Dictionary(grouping: model.displays, by: ScreenShape.of)
    }

    private var shown: [ScreenShape] {
        Self.shownShapes(of: model.displays)
    }

    /// The connected screens' shapes, in the card's order; KiwiVision's
    /// summary names the same ones (#3161).
    static func shownShapes(of displays: [Display]) -> [ScreenShape] {
        let connected = Set(displays.map(ScreenShape.of))
        return ScreenShape.allCases.filter(connected.contains)
    }

    private var hidden: [ScreenShape] {
        ScreenShape.allCases.filter { screens[$0] == nil }
    }

    var body: some View {
        SettingsSection(
            SettingsCatalog.layoutDefaults.maximizeCard,
            caption: L(
                "layout_defaults.maximize.caption",
                "How wide %1$@ makes a window, and how tall %2$@ "
                    + "makes it, for each shape of screen: a share of "
                    + "the screen, or a set size in points. A screen's "
                    + "shape comes from its size.",
                KeybindingCatalog.maximizeHeight.displayLabel(),
                KeybindingCatalog.maximizeWidth.displayLabel()
            ),
            help: MaximizeShapeText.thresholds
        ) {
            VStack(alignment: .leading, spacing: 8) {
                header
                ForEach(shown, id: \.self) { shape in
                    MaximizeShapeRow(
                        model: model,
                        shape: shape,
                        screens: screens[shape] ?? [],
                        columns: columns
                    )
                }
            }
            if !hidden.isEmpty {
                SettingsDisclosure(
                    SettingsCatalog.layoutDefaults.maximizeOtherShapes,
                    summary: hidden.map(MaximizeShapeText.name)
                        .joined(separator: ", ")
                ) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(hidden, id: \.self) { shape in
                            MaximizeShapeRow(
                                model: model,
                                shape: shape,
                                screens: [],
                                columns: columns
                            )
                        }
                    }
                }
            }
            ForEach(Self.rowsBelowTable, id: \.id) { key in
                row(key)
            }
            VStack(alignment: .leading, spacing: 4) {
                MaximizeChordCaption(
                    model: model,
                    command: KeybindingCatalog.maximizeHeight,
                    row: SettingsCatalog.shortcuts.maximizeHeightBinding
                )
                MaximizeChordCaption(
                    model: model,
                    command: KeybindingCatalog.maximizeWidth,
                    row: SettingsCatalog.shortcuts.maximizeWidthBinding
                )
            }
        }
        .onPreferenceChange(MaximizeColumns.Drawn.self) {
            columns = MaximizeColumns(drawn: $0)
        }
    }

    /// The column headings, one per census key in the card's order.
    private var header: some View {
        HStack(alignment: .bottom, spacing: MaximizeShapeRow.spacing) {
            Text(
                L("layout_defaults.maximize.screen_shape", "Screen shape")
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(LayoutDefaultsRowOrder.maximizeColumns, id: \.id) { key in
                headingCell(key)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: columns.width(of: key), alignment: .leading)
            }
        }
        .font(.callout)
        .foregroundStyle(SettingsTheme.ink2)
        .accessibilityHidden(true)
    }

    /// The card's census rows after its table's columns (#3280).
    nonisolated static var rowsBelowTable: [SettingKey] {
        Array(
            LayoutDefaultsRowOrder.maximize.dropFirst(
                LayoutDefaultsRowOrder.maximizeColumns.count
            )
        )
    }

    /// A row below the table, the search anchor of its census key.
    @ViewBuilder
    private func row(_ key: SettingKey) -> some View {
        switch key {
        case .behaviour(.maximizeFollowFocus):
            ToggleRow(
                label: controls.maximizeFollowFocus.text,
                isOn: $model.config.settings.maximize.followFocus,
                help: Self.followFocusHelp
            )
            .searchAnchored(
                SettingsCatalog.layoutDefaults.maximizeFollowFocus
            )
        case .kiwishelf(.maximizedVisibility):
            showBarsRow
        default:
            let _ = assertionFailure(
                "unrendered Maximize row: \(key.id)"
            )
            EmptyView()
        }
    }

    /// The bars-at-the-edge row, greyed while every bar and the
    /// Pocket are Hidden, its reason a live link to KiwiShelf drawn
    /// outside the grey (#3346 ▸ 9).
    @ViewBuilder private var showBarsRow: some View {
        let reason = LayoutDefaultsGates(settings: model.config.settings)
            .inertReason(for: .kiwishelf(.maximizedVisibility))
        ToggleRow(
            label: controls.maximizeShowBars.text,
            isOn: showsBars,
            help: Self.showBarsHelp,
            disabled: reason != nil
        )
        .searchAnchored(SettingsCatalog.layoutDefaults.maximizeShowBars)
        if let reason {
            CrossReferenceRow(
                prose: LayoutDefaultsGateHelp.sentence(for: reason),
                linkTitle: SettingsDestination.bars.title,
                destination: .bars,
                row: SettingsCatalog.bars.kiwishelfCard
            )
            .font(.caption)
            .padding(.leading, ToggleRow.captionIndent)
        }
    }

    /// The bars-at-the-edge checkbox over the two-case leaf (#3346):
    /// on is Auto.
    private var showsBars: Binding<Bool> {
        Binding(
            get: {
                model.config.settings.kiwishelf.maximizedVisibility == .auto
            },
            set: {
                model.config.settings.kiwishelf.maximizedVisibility =
                    $0 ? .auto : .hidden
            }
        )
    }

    /// A column's heading, the search anchor of its census key.
    @ViewBuilder
    private func headingCell(_ key: SettingKey) -> some View {
        switch key {
        case .behaviour(.maximizeHeightShare):
            Text(controls.maximizeHeightShare.text)
                .searchAnchored(
                    SettingsCatalog.layoutDefaults.maximizeHeightShare
                )
        case .behaviour(.maximizeWidthShare):
            Text(controls.maximizeWidthShare.text)
                .searchAnchored(
                    SettingsCatalog.layoutDefaults.maximizeWidthShare
                )
        case .behaviour(.maximizeAnchor):
            Text(L("layout_defaults.maximize.from", "From"))
                .searchAnchored(
                    SettingsCatalog.layoutDefaults.maximizeAnchor
                )
        default:
            let _ = assertionFailure(
                "unrendered Maximize column: \(key.id)"
            )
            EmptyView()
        }
    }

    /// A column's catalog control, whose label names its cells.
    static func control(_ key: SettingKey) -> SettingsControl? {
        switch key {
        case .behaviour(.maximizeHeightShare):
            SettingsCatalog.layoutDefaults.maximizeHeightShare
        case .behaviour(.maximizeWidthShare):
            SettingsCatalog.layoutDefaults.maximizeWidthShare
        case .behaviour(.maximizeAnchor):
            SettingsCatalog.layoutDefaults.maximizeAnchor
        default:
            nil
        }
    }

    /// The follow-focus row's `?` (#3280): what off does, what the
    /// switch does, its
    /// two-window cost (a raise on Monocle, #3063), and that it
    /// reaches only the next Maximize.
    static var followFocusHelp: String {
        L(
            "layout_defaults.maximize.follow_focus.help",
            "Off: focusing another window ends the Maximize. "
                + "On: the window you focus takes over the Maximize, "
                + "in the same shape, and the one you left shrinks "
                + "back to its place. Each focus step resizes both "
                + "windows, except a full Maximize on a Monocle "
                + "Space, where it only "
                + "brings the window forward. A change here applies "
                + "from the next Maximize, not to one already on screen."
        )
    }

    /// The bars-at-the-edge row's `?` (#3346): what Auto adds, what
    /// it reaches, and what it leaves alone.
    static var showBarsHelp: String {
        L(
            "layout_defaults.maximize.show_bars.help",
            "While a window is maximized, the bars and the Pocket "
                + "do not cover it. With this on, moving the pointer "
                + "to a bar's screen edge brings that bar in over the "
                + "window. It also applies to \u{201C}%1$@\u{201D} in "
                + "%2$@. A bar's shortcut shows it either way. "
                + "Anything set to \u{201C}%3$@\u{201D} stays out of "
                + "sight.",
            LayoutHelp.monocleMaximizeWindowsLabel,
            L("layout.monocle.name", "Monocle"),
            L("bar.visibility.hidden", "Hidden")
        )
    }

    /// An anchor's name, the pop-up's and the diff row's.
    static func anchorName(_ anchor: MaximizeAnchor) -> String {
        switch anchor {
        case .center:
            L("layout_defaults.maximize.anchor.center", "Center")
        case .inPlace:
            L("layout_defaults.maximize.anchor.in_place", "Where it is")
        }
    }
}

/// The line under a share row naming the chord that uses it, read
/// from the live binding, and the Shortcuts row it is set in
/// (#3062). A binding passing its own share reads as none, since
/// that chord ignores this setting.
struct MaximizeChordCaption: View {
    @ObservedObject var model: SettingsModel
    let command: NavCommand
    let row: SettingsControl

    var body: some View {
        let chord = ShortcutsOpenBinding.comboGlyphs(
            core: model.core,
            lua: command.lua
        )
        let prose = Self.prose(name: command.displayLabel(), chord: chord)
        CrossReferenceRow(
            prose: prose,
            linkTitle: L(
                "layout_defaults.maximize.xref_link",
                "%1$@ ▸ %2$@",
                SettingsDestination.shortcuts.title,
                SettingsCatalog.shortcuts.sizeFloat.text
            ),
            destination: .shortcuts,
            row: row
        )
    }

    /// The sentence for `name`'s live chord, or for none bound.
    static func prose(name: String, chord: String?) -> String {
        guard let chord else {
            return L(
                "layout_defaults.maximize.xref.no_shortcut",
                "%1$@ has no shortcut. Give it one in %2$@.",
                name,
                CrossReferenceRow.linkSlot
            )
        }
        return L(
            "layout_defaults.maximize.xref.shortcut",
            "%1$@ is on %2$@. Change it in %3$@.",
            name,
            chord,
            CrossReferenceRow.linkSlot
        )
    }
}
