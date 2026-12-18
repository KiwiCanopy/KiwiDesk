import KiwiDeskCore
import SwiftUI

/// The look picker, full screen (#3038 ▸ Ruling 2026-11-23, style
/// E): the selected look's backdrop, the other looks as stripes
/// either side, the card in a frosted frame, its name below — and,
/// once a look is worn, the wave that opens the real desk; the drop
/// falls above it in its own view (`LookPickerDropView`).
struct LookPickerView: View {
    @ObservedObject var model: LookPickerModel
    @ObservedObject var reveal: LookPickerReveal
    let geometry: LookPickerGeometry
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency)
    private var reduceTransparency

    var body: some View {
        ZStack {
            picker
                .blur(radius: reveal.blur)
                .mask {
                    LookPickerHole(
                        centre: geometry.landing,
                        radius: reveal.holeRadius
                    )
                    .fill(style: FillStyle(eoFill: true))
                }
            if reveal.waveShown {
                LookPickerWave(
                    centre: geometry.landing,
                    radius: reveal.holeRadius,
                    rimOnly: reduceTransparency
                )
            }
        }
        .frame(width: geometry.screen.width, height: geometry.screen.height)
        .opacity(reveal.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(LookPickerText.panelName)
    }

    private var picker: some View {
        ZStack(alignment: .topLeading) {
            LookPickerBackdrop(
                model: model,
                pictures: model.pictures,
                grounds: model.grounds,
                geometry: geometry
            )
            LookPickerRow(
                model: model,
                pictures: model.pictures,
                geometry: geometry
            )
            LookPickerCaption(
                model: model,
                pictures: model.pictures,
                grounds: model.grounds,
                geometry: geometry
            )
        }
        .frame(
            width: geometry.screen.width,
            height: geometry.screen.height,
            alignment: .topLeading
        )
    }
}
