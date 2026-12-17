import KiwiDeskCore
import SwiftUI

/// The name under the card, its line and the key hint (#3038); after
/// ⌘S the name is a field holding the quick name, selected, which ↩
/// renames through and Esc keeps (ui-designer consult 2026-11-26).
struct LookPickerCaption: View {
    @ObservedObject var model: LookPickerModel
    @ObservedObject var pictures: LookPickerPictures
    @ObservedObject var grounds: LookPickerGrounds
    let geometry: LookPickerGeometry
    @FocusState private var nameFocused: Bool
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 4) {
            // The name block fades out, then the next one in, never
            // two names at once (ui-designer, 2026-11-26).
            ZStack {
                VStack(spacing: 4) {
                    name
                    if let entry = model.selected {
                        let line = LookPickerText.subtitle(entry, worn: worn)
                        // A blank line keeps its height, or the hint
                        // would jump from card to card.
                        Text(line.isEmpty ? " " : line)
                            .font(.system(size: 15, weight: .medium))
                            .accessibilityHidden(true)
                    }
                }
                .id(model.selection)
                .transition(nameSwap)
            }
            Text(
                LookPickerText.hint(
                    model.selected,
                    worn: worn,
                    naming: model.isNaming
                )
            )
            .font(.system(size: 15, weight: .medium))
            .padding(.top, 6)
            .accessibilityHidden(true)
            // Below the hint, which so stands still from card to card.
            if let own = model.selected?.ownWallpaper {
                LookPickerWallpaperButton(model: model, own: own)
                    .id(model.selection)
                    .transition(nameSwap)
            }
        }
        .foregroundStyle(
            onLight ? SettingsTheme.lookGround : SettingsTheme.plateInk
        )
        .shadow(
            color: onLight
                ? SettingsTheme.lookWindow.opacity(0.9)
                : SettingsTheme.visionVeil.opacity(0.7),
            radius: 14,
            y: onLight ? 0 : 2
        )
        .frame(width: geometry.screen.width)
        .offset(y: geometry.nameTop)
    }

    private var nameSwap: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(
                reduceMotion ? nil : .easeOut(duration: 0.16).delay(0.06)
            ),
            removal: .opacity.animation(
                reduceMotion ? nil : .easeOut(duration: 0.08)
            )
        )
    }

    private var onLight: Bool {
        let (entry, settings) = (model.selected, model.settings)
        let picture = pictures.picture(of: entry, over: settings)
        let shade =
            picture?.caption ?? grounds.shade(of: entry, over: settings)
        return shade?.onLight
            ?? (entry?.standsOnLight(picture, over: settings) == true)
    }

    private var worn: Bool { model.selection == model.wornIndex }

    @ViewBuilder
    private var name: some View {
        if let draft = model.nameDraft {
            TextField(
                "",
                text: Binding(
                    get: { draft },
                    set: { model.nameDraft = $0 }
                )
            )
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(.system(size: geometry.nameSize, weight: .bold))
            .frame(maxWidth: geometry.card.width)
            .focused($nameFocused)
            .onAppear { nameFocused = true }
            // The card speaks for the look; the field, open after
            // ⌘S, names what it edits.
            .accessibilityLabel(LookPickerText.nameField)
        } else {
            Text(model.selected.map(LookPickerText.name) ?? "")
                .font(.system(size: geometry.nameSize, weight: .bold))
                .lineLimit(1)
                .accessibilityHidden(true)
        }
    }
}
