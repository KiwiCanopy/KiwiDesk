import AppKit
import KiwiDeskCore
import SwiftUI

/// A Space in the New Screen Setup picture (#3644 ▸ previews item
/// 1): a chip whose pull-down follows the main screen or moves it to
/// a "Screen N", a checkmark on its place (#3805). No drag: a pick
/// is its own undo and keeps one keyboard path. Where nothing moves
/// — one screen, the Standard, New — the chip is a plain label,
/// greyed under New.
struct NewScreenSetupSpaceChip: View {
    @ObservedObject var model: NewScreenSetupModel
    let space: SpaceID

    var body: some View {
        if model.movesSpaces {
            menu
        } else {
            // The movable chip's size and plate, so a radio flip
            // changes only the grey.
            Text(space.raw)
                .font(.system(size: NSFont.smallSystemFontSize))
                .foregroundStyle(SettingsTheme.ink)
                .lineLimit(1)
                .chipPlate()
                .opacity(model.greysPicture ? 0.4 : 1)
                .accessibilityLabel(space.raw)
        }
    }

    /// What VoiceOver hears: its screen, or that it follows the
    /// main screen, which the arrow alone says on screen.
    private func value(_ current: Int?) -> String {
        if model.followingMain.contains(space) || current == nil {
            return NewScreenSetupWords.followsMain
        }
        return current.map(ScreenNumberBadge.face) ?? ""
    }

    private var menu: some View {
        let current = model.screenNumber(of: space)
        let follows = model.followingMain.contains(space)
        return Menu {
            Toggle(
                NewScreenSetupWords.followsMain,
                isOn: Binding(
                    get: { follows },
                    set: { _ in model.followMain(space) }
                )
            )
            Divider()
            ForEach(1...max(model.screens.count, 1), id: \.self) {
                number in
                Toggle(
                    ScreenNumberBadge.face(number),
                    isOn: Binding(
                        get: { !follows && current == number },
                        set: { _ in
                            model.move(space, toScreen: number)
                        }
                    )
                )
            }
        } label: {
            // The Screens page's Main-role glyph (#3644 ▸ previews
            // item 1).
            if model.followingMain.contains(space) {
                Label(space.raw, systemImage: "arrow.right")
            } else {
                Text(space.raw)
            }
        }
        .menuStyle(.borderlessButton)
        // AppKit draws the title in the control font, so the size
        // is the control's, never a `.font` (gui-swiftui.md ▸ #3415).
        .controlSize(.small)
        .neutralMenuLabel()
        .fixedSize()
        .chipPlate()
        .menuTriggerHover()
        .accessibilityLabel(
            NewScreenSetupWords.spaceLabel(space.raw)
        )
        .accessibilityValue(value(current))
    }
}

/// The heal's temporary Space on a screen the profile leaves empty
/// (#3802): the profile chip's plate with the Space Bar's hourglass,
/// a plain label, since nothing moves it — a profile Space moved to
/// its screen replaces it.
struct NewScreenSetupSeedChip: View {
    @ObservedObject var model: NewScreenSetupModel
    let space: SpaceID

    var body: some View {
        HStack(spacing: 3) {
            Text(space.raw)
            Image(systemName: "hourglass")
                .font(.caption2)
                .accessibilityHidden(true)
        }
        .font(.system(size: NSFont.smallSystemFontSize))
        .foregroundStyle(SettingsTheme.ink)
        .lineLimit(1)
        .chipPlate()
        .opacity(model.greysPicture ? 0.4 : 1)
        .help(NewScreenSetupWords.seedHelp(moves: model.movesSpaces))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NewScreenSetupWords.seedLabel(space.raw))
    }
}

extension View {
    /// A New Screen Setup Space chip's plate, movable or not.
    fileprivate func chipPlate() -> some View {
        padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Capsule().fill(SettingsTheme.chipRest))
            .overlay(Capsule().strokeBorder(SettingsTheme.chipEdge))
    }
}
