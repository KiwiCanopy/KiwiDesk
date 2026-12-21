import SwiftUI

/// A feature you switch on, as a card (#4152 ▸ Ruling 9): a
/// checkbox whose label is a symbol, the card's title and a line
/// on what the feature does, then its options behind a labelled
/// disclosure row. The options grey while the feature is off; the
/// row itself stays live, so a shut drawer still opens (#527).
///
/// The title labels the checkbox, and the summary is its hint;
/// the checkbox speaks its own on or off. `help` and `accessory`
/// sit outside the toggle, so a click on them never flips it.
struct BehaviourCard<Accessory: View, Options: View>: View {
    private let control: SettingsControl
    private let symbol: String
    private let summary: String
    @Binding private var isOn: Bool
    private let help: String?
    @ViewBuilder private let accessory: () -> Accessory
    @ViewBuilder private let options: () -> Options

    @MainActor init(
        _ control: SettingsControl,
        symbol: String,
        summary: String,
        isOn: Binding<Bool>,
        help: String? = nil,
        @ViewBuilder accessory: @escaping () -> Accessory,
        @ViewBuilder options: @escaping () -> Options
    ) {
        self.control = control
        self.symbol = symbol
        self.summary = summary
        self._isOn = isOn
        self.help = help
        self.accessory = accessory
        self.options = options
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            face
            options()
        }
        .padding(SettingsMetrics.sectionPlateInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SettingsCardPlate())
        .hoistsNestedRevealAnchors()
        .searchAnchorCard(control)
        .reportsSectionFrame(control)
    }

    private var face: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Toggle(isOn: $isOn) { label }
                .toggleStyle(.checkbox)
                .accessibilityLabel(control.text)
                .accessibilityHint(summary)
            if let help {
                HelpButton(explanation: help, subject: control.text)
            }
            Spacer(minLength: 8)
            accessory()
        }
    }

    private var label: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .foregroundStyle(
                    isOn ? SettingsTheme.accent : SettingsTheme.ink2
                )
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(control.text)
                    .font(.headline)
                    .foregroundStyle(SettingsTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                    .searchFlashHeader(control)
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension BehaviourCard where Accessory == EmptyView {
    @MainActor init(
        _ control: SettingsControl,
        symbol: String,
        summary: String,
        isOn: Binding<Bool>,
        help: String? = nil,
        @ViewBuilder options: @escaping () -> Options
    ) {
        self.init(
            control,
            symbol: symbol,
            summary: summary,
            isOn: isOn,
            help: help,
            accessory: { EmptyView() },
            options: options
        )
    }
}
