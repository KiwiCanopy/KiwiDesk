import SwiftUI

/// A Shortcuts row that holds a setting rather than a key (#2670):
/// the shortcut rows' columns, its value control in the recorder's
/// footprint and its "Applies to" control in their reach column, so
/// every such row lines up with the key rows around it. The one
/// door for such a row (`ShortcutSettingRowSeamTests`).
struct ShortcutSettingRow<Reach: View, Control: View>: View {
    /// Drawn twin of the control's own spoken name.
    let title: String
    /// Its `?`, nil for a row whose title says it all (#3089).
    let help: String?
    /// What the `?` names for VoiceOver; the title unless a group
    /// heading names the subject better.
    let helpSubject: String
    let reach: Reach
    let control: Control
    /// An on/off's leading checkbox, which carries the title in
    /// place of the drawn label (#2439, #3089); nil for a row whose
    /// value control sits in the footprint.
    var checkbox: Binding<Bool>?
    /// Why the checkbox is greyed, nil while it is live.
    var checkboxGrey: String?
    /// Whose columns the row takes (owner, 2026-11-17).
    var columns: Columns = .shortcuts
    @Environment(\.keybindingReservesTrashSlot)
    private var reservesTrashSlot
    @Environment(\.gestureColumns) private var gestureColumns

    init(
        title: String,
        help: String?,
        helpSubject: String? = nil,
        @ViewBuilder reach: () -> Reach,
        @ViewBuilder control: () -> Control
    ) {
        self.title = title
        self.help = help
        self.helpSubject = helpSubject ?? title
        self.reach = reach()
        self.control = control()
    }

    /// This row on `columns`' metrics.
    func columns(_ columns: Columns) -> Self {
        var row = self
        row.columns = columns
        return row
    }

    /// The glyph every setting row draws in its icon slot.
    static var settingGlyph: String { "slider.horizontal.3" }

    /// The key rows' columns, or a gesture card's: its icon on the
    /// gesture icons and its reach on theirs, by their own metrics
    /// (owner, 2026-11-17).
    enum Columns {
        case shortcuts, gestures
    }

    var body: some View {
        switch columns {
        case .shortcuts: shortcutsRow
        case .gestures: gesturesRow
        }
    }

    private var shortcutsRow: some View {
        HStack(alignment: .firstTextBaseline) {
            // A setting row wears the one setting glyph, never a
            // topic's (owner, 2026-10-27).
            IconGlyphLabel(icon: Self.settingGlyph)
                .frame(width: SettingsMetrics.shortcutIconSlot)
                .accessibilityHidden(true)
            titled
            Spacer()
            ShortcutReachSlot { reach }
            // A checkbox's title runs across the key column, which
            // its row has no use for (#4152 ▸ lane 5b).
            if checkbox == nil {
                KeyRecorderField.footprint.overlay { control }
            }
            if reservesTrashSlot {
                AppRuleDeleteButton.slot
            }
        }
    }

    /// `GestureListRow`'s columns, spelled from its constants.
    private var gesturesRow: some View {
        HStack(spacing: GestureListRow.rowGap) {
            HStack(
                alignment: checkbox == nil ? .center : .firstTextBaseline,
                spacing: GestureListRow.columnGap
            ) {
                Color.clear.frame(
                    width: GestureListRow.disclosureWidth,
                    height: 1
                )
                IconGlyphLabel(icon: Self.settingGlyph)
                    .frame(width: GestureIcon.width)
                    .accessibilityHidden(true)
                titled
            }
            Spacer(minLength: GestureListRow.rowGap)
            GestureReachColumn { reach }
            // A checkbox's title takes the empty footprint where no
            // reach column has to line up past it.
            if checkbox == nil || gestureColumns.reach > 0 {
                GestureChordRecorder.footprint
                    .overlay(alignment: .leading) { control }
            }
            AppRuleDeleteButton.slot
        }
    }

    @ViewBuilder private var titled: some View {
        if let checkbox {
            Toggle(title, isOn: checkbox)
                .toggleStyle(.checkbox)
                .modifier(
                    GreyOut(
                        active: checkboxGrey != nil,
                        help: checkboxGrey ?? ""
                    )
                )
        } else {
            Text(title)
                .accessibilityHidden(true)
        }
        if let help {
            HelpButton(explanation: help, subject: helpSubject)
        }
    }
}

extension ShortcutSettingRow where Reach == EmptyView {
    init(
        title: String,
        help: String?,
        @ViewBuilder control: () -> Control
    ) {
        self.init(
            title: title,
            help: help,
            reach: { EmptyView() },
            control: control
        )
    }
}

extension ShortcutSettingRow where Control == EmptyView {
    /// An on/off setting: a leading checkbox carrying the title,
    /// greyed with `grey` as its reason (#2439, #3089).
    init(
        title: String,
        help: String?,
        isOn: Binding<Bool>,
        grey: String? = nil,
        columns: Columns = .shortcuts,
        @ViewBuilder reach: () -> Reach
    ) {
        self.init(
            title: title,
            help: help,
            reach: reach,
            control: { EmptyView() }
        )
        checkbox = isOn
        checkboxGrey = grey
        self.columns = columns
    }
}
