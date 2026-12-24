import KiwiDeskCore
import SwiftUI

/// A feature you switch on, as a card (#4152 ▸ Ruling 9): a
/// checkbox whose label is a symbol, the card's title and a line
/// on what the feature does, then its options behind a labelled
/// row the card draws, or no row where it has none. The adopter
/// greys the options while the feature is off; the row itself stays
/// live (#527), its `?` saying why and its shut summary saying the
/// values wait.
///
/// The title labels the checkbox, and the summary is its hint;
/// the checkbox speaks its own on or off. `help` sits right after
/// the title and `accessory` at the face's trailing edge, both
/// outside the toggle, so a click on them never flips it.
struct BehaviourCard<Accessory: View, Children, Options: View>: View {
    /// The options row: its drawer, what its shut row says and its
    /// own `?`. An adopter hands `offReason` exactly while it greys
    /// the options, and `holdsNothing` when the summary reads unset.
    struct OptionsRow {
        let drawer: SettingsDrawer<Children>
        let summary: String
        var isExpanded: Binding<Bool>? = nil
        var holdsNothing = false
        var help: String? = nil
        var offReason: String? = nil
    }

    private let control: SettingsControl
    private let symbol: String
    private let summary: String
    @Binding private var isOn: Bool
    private let help: String?
    private let row: OptionsRow?
    @ViewBuilder private let accessory: () -> Accessory
    @ViewBuilder private let options: () -> Options

    @MainActor init(
        _ control: SettingsControl,
        symbol: String,
        summary: String,
        isOn: Binding<Bool>,
        help: String? = nil,
        row: OptionsRow?,
        @ViewBuilder accessory: @escaping () -> Accessory,
        @ViewBuilder options: @escaping () -> Options
    ) {
        self.control = control
        self.symbol = symbol
        self.summary = summary
        self._isOn = isOn
        self.help = help
        self.row = row
        self.accessory = accessory
        self.options = options
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            face
            if let row { optionsRow(row) }
        }
        .padding(SettingsMetrics.sectionPlateInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SettingsCardPlate())
        .hoistsNestedRevealAnchors()
        .searchAnchorCard(control)
        .reportsSectionFrame(control)
    }

    private func optionsRow(_ row: OptionsRow) -> some View {
        SettingsDisclosure(
            row.drawer,
            chrome: .behaviour,
            isExpanded: row.isExpanded,
            summary: Self.rowSummary(
                row.summary,
                isOn: isOn || row.holdsNothing
            )
        ) {
            options()
        } accessory: {
            if let rowHelp = Self.rowHelp(
                help: row.help,
                offReason: row.offReason
            ) {
                HelpButton(
                    explanation: rowHelp,
                    subject: row.drawer.control.text
                )
            }
        }
    }

    /// While off, the shut row's values are not in effect, and it
    /// says so (gui.md ▸ Config presence expands the surface); a
    /// row holding nothing says nothing more.
    static func rowSummary(_ summary: String, isOn: Bool) -> String {
        isOn
            ? summary
            : L("behaviour_card.idle", "%1$@ (not in effect)", summary)
    }

    /// The row's `?`: its own help, then why the options are grey.
    /// The adopter's reason is shown exactly as handed: the card
    /// adds no gate of its own, so the grey decides it alone.
    static func rowHelp(help: String?, offReason: String?) -> String? {
        let parts = [help, offReason].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }

    /// The title line — checkbox, `?` 6 pt after the title, then
    /// the accessory — over the summary, which starts on the
    /// title's edge (docs/ui-patterns.md ▸ Help & cross-references).
    private var face: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                // The checkbox merges its label into one element, so
                // the heading trait goes on it, not on the title.
                Toggle(isOn: $isOn) { label }
                    .toggleStyle(.checkbox)
                    .accessibilityLabel(control.text)
                    .accessibilityHint(summary)
                    .accessibilityAddTraits(.isHeader)
                if let help {
                    HelpButton(explanation: help, subject: control.text)
                }
                Spacer(minLength: 8)
                accessory()
            }
            HStack(spacing: 0) {
                // A hidden twin of the checkbox and symbol sets the
                // summary on the title's edge at any checkbox width.
                Toggle(isOn: .constant(false)) { lead }
                    .toggleStyle(.checkbox)
                    .hidden()
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
    }

    private var label: some View {
        HStack(alignment: .center, spacing: 8) {
            symbolImage
            Text(control.text)
                .font(.headline)
                .foregroundStyle(SettingsTheme.ink)
                .searchFlashHeader(control)
        }
    }

    /// The label's lead before its title: the symbol and its gap.
    private var lead: some View {
        HStack(spacing: 8) {
            symbolImage
            Color.clear.frame(width: 0, height: 0)
        }
    }

    private var symbolImage: some View {
        Image(systemName: symbol)
            .font(.system(size: 16))
            .foregroundStyle(
                isOn ? SettingsTheme.accent : SettingsTheme.ink2
            )
            .frame(width: 22)
            .accessibilityHidden(true)
    }
}

extension BehaviourCard where Accessory == EmptyView {
    @MainActor init(
        _ control: SettingsControl,
        symbol: String,
        summary: String,
        isOn: Binding<Bool>,
        help: String? = nil,
        row: OptionsRow,
        @ViewBuilder options: @escaping () -> Options
    ) {
        self.init(
            control,
            symbol: symbol,
            summary: summary,
            isOn: isOn,
            help: help,
            row: row,
            accessory: { EmptyView() },
            options: options
        )
    }
}

extension BehaviourCard
where
    Accessory == EmptyView, Children == SettingsNoChildren,
    Options == EmptyView
{
    /// A feature with no options draws its face alone.
    @MainActor init(
        _ control: SettingsControl,
        symbol: String,
        summary: String,
        isOn: Binding<Bool>,
        help: String? = nil
    ) {
        self.init(
            control,
            symbol: symbol,
            summary: summary,
            isOn: isOn,
            help: help,
            row: nil,
            accessory: { EmptyView() },
            options: { EmptyView() }
        )
    }
}
