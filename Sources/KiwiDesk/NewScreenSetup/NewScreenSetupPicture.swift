import KiwiDeskCore
import SwiftUI

/// The connected screens as the picked profile numbers them
/// (#3648): the Screens page's own cards (`ScreenCardFrame`) laid out
/// by its arrangement (`ScreenArrangement.layout`), each with its
/// number pop-up (`ScreenNumberMenu`), its number large, the Spaces
/// that number brings and, where the profile knew a screen, whether
/// it keeps its number. Redrawn when the pick changes.
struct NewScreenSetupPicture: View {
    @ObservedObject var model: NewScreenSetupModel
    static let height: CGFloat = 200

    var body: some View {
        let screens = model.screens
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let layout = ScreenArrangement.layout(
                    displays: screens.map(\.display),
                    mainID: PositionalDisplays.liveMainID,
                    canvas: proxy.size,
                    hostsChips: false
                )
                let origin = ScreenArrangement.origin(
                    of: layout.contentSize,
                    in: proxy.size
                )
                ZStack(alignment: .topLeading) {
                    ForEach(layout.displays) { drawn in
                        if let screen = screens.first(where: {
                            $0.id == drawn.id
                        }) {
                            card(screen, size: drawn.rect.size)
                                .offset(
                                    x: origin.x + drawn.rect.minX,
                                    y: origin.y + drawn.rect.minY
                                )
                        }
                    }
                }
            }
            .frame(height: Self.height)
            ForEach(captions(screens), id: \.self) { line in
                Text(line)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func card(
        _ screen: NewScreenSetupScreen,
        size: CGSize
    ) -> some View {
        ScreenCardFrame(
            size: size,
            isMain: screen.display.id == PositionalDisplays.liveMainID,
            risen: false,
            edgeHovers: false
        ) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) {
                    ScreenNumberMenu(
                        number: screen.number,
                        count: model.screens.count,
                        label: NewScreenSetupWords.numberLabel(
                            screenName(screen)
                        ),
                        pick: {
                            model.setNumber(
                                $0,
                                forScreenNumbered: screen.number
                            )
                        }
                    )
                    .font(.caption)
                    .padding(.trailing, 4)
                    .layoutPriority(3)
                    Text(screenName(screen))
                        .font(.caption)
                        .foregroundStyle(SettingsTheme.ink2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Text("\(screen.number)")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(SettingsTheme.ink)
                    .accessibilityHidden(true)
                Text(
                    screen.spaces.map(\.description)
                        .joined(separator: " · ")
                )
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink)
                .lineLimit(2)
                Spacer(minLength: 0)
                if let tag = tag(screen) {
                    Text(tag)
                        .font(.caption2)
                        .foregroundStyle(SettingsTheme.ink2)
                }
            }
            .padding(ScreenCardChips.cardPadding)
        }
    }

    /// The screen's name, a twin by its position (#3502).
    private func screenName(_ screen: NewScreenSetupScreen) -> String {
        SettingsModel.displaysLabel(
            screen.display,
            among: model.screens.map(\.display)
        )
    }

    /// The tags, only where the profile knew at least one screen.
    private func tag(_ screen: NewScreenSetupScreen) -> String? {
        guard let name = model.shown,
            model.screens.contains(where: \.keeps)
        else { return nil }
        return screen.keeps
            ? NewScreenSetupWords.keepsTag(screen.number, profile: name)
            : NewScreenSetupWords.newTag(screen.number)
    }

    /// One sentence per screen where the profile knew one, the
    /// Standard's rule under New, then how to swap two screens.
    private func captions(_ screens: [NewScreenSetupScreen]) -> [String] {
        var lines: [String] = []
        if let name = model.shown, screens.contains(where: \.keeps) {
            lines += screens.map { screen in
                let label = screenName(screen)
                return screen.keeps
                    ? NewScreenSetupWords.keepsCaption(
                        label,
                        number: screen.number,
                        profile: name
                    )
                    : NewScreenSetupWords.takesCaption(
                        label,
                        number: screen.number
                    )
            }
        } else if model.shown == nil {
            lines.append(NewScreenSetupWords.standardCaption)
        }
        lines.append(NewScreenSetupWords.pictureCaption)
        return lines
    }
}
