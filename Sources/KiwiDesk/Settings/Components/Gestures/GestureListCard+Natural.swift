import KiwiDeskCore
import SwiftUI

/// The Natural scrolling row a gesture card leads with.
extension GestureListCard {
    /// Apple's own name over System · On · Off (#3200) in the shared
    /// setting row (#2670): the value a pop-up over the recorder
    /// footprint, its "Applies to" in the reach column.
    var naturalRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            ShortcutSettingRow(
                title: ScrollGestureWords.natural,
                help: nil,
                reach: { naturalReach },
                control: { naturalPicker }
            )
            // On the bound rows' columns, as Long swipes is (#3401).
            .columns(.gestures)
            if device == .trackpad {
                Text(GestureListWords.magicMouseCaption)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .padding(.leading, GestureListRow.textIndent)
            }
            // Natural scrolling is no layer's (#3535 ▸ Ruling 3.4).
            if ShortcutsGates(config: model.config).layersExist {
                Text(LayerScopeWords.everyLayer)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .padding(.leading, GestureListRow.textIndent)
            }
        }
    }

    @ViewBuilder private var naturalReach: some View {
        let field: ScrollGestureField =
            device == .mouse ? .naturalMouse : .naturalTrackpad
        if model.offersReachColumn,
            let reading = model.scrollReach(field.rawValue)
        {
            RuleReachControl(
                model: model,
                family: .scroll,
                app: field.rawValue,
                subject: ScrollGestureWords.label(field),
                reading: reading,
                value: ScrollGestureWords.value(
                    field.value(in: model.config.scrollGesture)
                ),
                compact: true
            )
        }
    }

    /// Hugs its value: "Desactivado" and its chevron fit the
    /// footprint in every locale (#3281).
    private var naturalPicker: some View {
        Picker(ScrollGestureWords.natural, selection: natural) {
            ForEach(NaturalScrolling.allCases, id: \.self) {
                Text(ScrollGestureWords.natural($0)).tag($0)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .fixedSize()
        .accessibilityLabel(naturalSpoken)
        .accessibilityValue(ScrollGestureWords.natural(natural.wrappedValue))
    }

    private var naturalSpoken: String {
        L(
            "shortcuts.gestures.scroll.natural_spoken",
            "%1$@, %2$@",
            GestureListWords.device(device),
            ScrollGestureWords.natural
        )
    }

    private var natural: Binding<NaturalScrolling> {
        switch device {
        case .mouse: $model.config.scrollGesture.naturalMouse
        case .trackpad: $model.config.scrollGesture.naturalTrackpad
        }
    }
}
