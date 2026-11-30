import KiwiDeskCore
import SwiftUI

/// The connected screens as the picked profile numbers them
/// (#3648): the Screens page's own cards (`ScreenCardFrame`) laid out
/// by its arrangement (`ScreenArrangement.layout`), each with its
/// number pop-up (`ScreenNumberMenu`), the Spaces that number brings
/// and, where the profile knew a screen, whether it keeps its number.
/// Redrawn when the pick changes.
struct NewScreenSetupPicture: View {
    @ObservedObject var model: NewScreenSetupModel
    static let height: CGFloat = 200
    /// One screen's picture: a confirmation, its card a list of
    /// chips with nowhere to go (#3644 ▸ previews item 2).
    static let oneScreenHeight: CGFloat = 110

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
            .frame(
                height: screens.count == 1
                    ? Self.oneScreenHeight : Self.height
            )
            ForEach(captions(screens), id: \.self) { line in
                caption(line)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                caption(lastCaption(screens))
                Spacer(minLength: 0)
                if model.isEdited {
                    Button(
                        NewScreenSetupWords.restore,
                        action: model.restoreSuggestion
                    )
                    .buttonStyle(.link)
                    .font(.callout)
                }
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
                .disabled(model.greysPicture)
                // Under the header, so a short card clips the list,
                // never the tag the pick changes.
                if let tag = tag(screen) {
                    Text(tag)
                        .font(.caption2)
                        .foregroundStyle(SettingsTheme.ink2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                FlowLayout(spacing: 4) {
                    ForEach(screen.spaces, id: \.self) { space in
                        NewScreenSetupSpaceChip(model: model, space: space)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(ScreenCardChips.cardPadding)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            ScreenCardHeader.spokenName(screenName(screen), isMain: isMain)
        )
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
        guard let name = model.picked,
            model.screens.contains(where: \.keeps)
        else { return nil }
        return screen.keeps
            ? NewScreenSetupWords.keepsTag(screen.number, profile: name)
            : NewScreenSetupWords.newTag(screen.number)
    }

    private func caption(_ line: String) -> some View {
        Text(line)
            .font(.callout)
            .foregroundStyle(SettingsTheme.ink2)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// One sentence per screen where the profile knew one, the
    /// Standard's rule under New, then one per screen that also
    /// shows another number's Spaces (#3644 ▸ previews item 1).
    private func captions(_ screens: [NewScreenSetupScreen]) -> [String] {
        var lines: [String] = []
        if let name = model.picked, screens.contains(where: \.keeps) {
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
        } else if model.picked == nil {
            lines.append(NewScreenSetupWords.standardCaption)
        }
        for screen in screens {
            for group in model.moved(onto: screen) {
                lines.append(
                    NewScreenSetupWords.movedCaption(
                        screenName(screen),
                        from: group.from,
                        spaces: LocalizedList.join(
                            group.spaces.map(\.raw)
                        )
                    )
                )
            }
        }
        return lines
    }

    /// How the picture answers: a move and a swap where the chips
    /// move, the one screen's whole list, else the swap alone.
    private func lastCaption(_ screens: [NewScreenSetupScreen]) -> String {
        if model.movesSpaces { return NewScreenSetupWords.movesCaption }
        if screens.count == 1, let name = model.picked {
            return NewScreenSetupWords.oneScreenCaption(name)
        }
        return NewScreenSetupWords.pictureCaption
    }
}
