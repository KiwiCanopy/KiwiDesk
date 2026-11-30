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
        let mainID = SettingsModel.mainDisplay(
            among: screens.map(\.display)
        )?.id
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let drawn = Self.cards(
                    screens.map(\.display),
                    mainID: mainID,
                    in: proxy.size
                )
                ZStack(alignment: .topLeading) {
                    ForEach(drawn) { entry in
                        if let screen = screens.first(where: {
                            $0.id == entry.id
                        }) {
                            card(
                                screen,
                                size: entry.rect.size,
                                isMain: screen.id == mainID
                            )
                            .offset(x: entry.rect.minX, y: entry.rect.minY)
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
    }

    /// The cards as the Screens arrangement lays them out, centred
    /// in `canvas` on their bounding box.
    static func cards(
        _ displays: [Display],
        mainID: DisplayID?,
        in canvas: CGSize
    ) -> [ScreenArrangement.Drawn] {
        let layout = ScreenArrangement.layout(
            displays: displays,
            mainID: mainID,
            canvas: canvas,
            hostsChips: false
        )
        // The layout's rects start at zero; its contentSize is unset
        // without chips, so size the box from the rects.
        guard let first = layout.displays.first else { return [] }
        let box = layout.displays.dropFirst()
            .reduce(first.rect) { $0.union($1.rect) }
        let origin = ScreenArrangement.origin(of: box.size, in: canvas)
        return layout.displays.map {
            ScreenArrangement.Drawn(
                display: $0.display,
                rect: $0.rect.offsetBy(dx: origin.x, dy: origin.y)
            )
        }
    }

    private func card(
        _ screen: NewScreenSetupScreen,
        size: CGSize,
        isMain: Bool
    ) -> some View {
        ScreenCardFrame(
            size: size,
            isMain: isMain,
            risen: false,
            edgeHovers: false
        ) {
            VStack(alignment: .leading, spacing: 4) {
                ScreenCardHeader(
                    number: screen.number,
                    count: model.screens.count,
                    label: NewScreenSetupWords.numberLabel(
                        screenName(screen)
                    ),
                    fits: { _ in true },
                    pick: {
                        model.setNumber($0, forScreenNumbered: screen.number)
                    },
                    name: screenName(screen),
                    isMain: isMain
                )
                // Under the header, so a short card clips the list,
                // never the tag the pick changes.
                if let tag = tag(screen) {
                    Text(tag)
                        .font(.caption2)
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
            }
            .padding(ScreenCardChips.cardPadding)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(screenName(screen))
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
