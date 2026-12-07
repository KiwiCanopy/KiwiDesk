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
            // One screen too: a shorter canvas narrows the card until
            // the main chip leaves no room for the screen's name.
            .frame(height: Self.height)
            ForEach(captions(screens), id: \.self) { line in
                caption(line)
            }
            if model.movesSpaces,
                screens.contains(where: { $0.seed != nil }),
                let name = model.picked
            {
                caption(NewScreenSetupWords.temporaryCaption(name))
            }
            if model.fixesArrangement, screens.count > 1,
                let name = model.picked
            {
                caption(NewScreenSetupWords.knownCaption(name))
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                caption(lastCaption(screens))
                Spacer(minLength: 0)
                if model.isEdited {
                    Button(
                        NewScreenSetupWords.restore,
                        action: model.restoreSuggestion
                    )
                    .settingsActionButton()
                    .controlSize(.small)
                    .disabled(model.greysPicture)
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
                    // Following main first, then pinned (#3805).
                    ForEach(followingFirst(screen.spaces), id: \.self) {
                        space in
                        NewScreenSetupSpaceChip(model: model, space: space)
                    }
                    if let seed = screen.seed {
                        NewScreenSetupSeedChip(model: model, space: seed)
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

    /// `spaces` with those following the main screen ahead.
    private func followingFirst(_ spaces: [SpaceID]) -> [SpaceID] {
        let follows = spaces.filter { model.followingMain.contains($0) }
        return follows + spaces.filter { !follows.contains($0) }
    }

    /// The screen's name, a twin by its position (#3502).
    private func screenName(_ screen: NewScreenSetupScreen) -> String {
        SettingsModel.displaysLabel(
            screen.display,
            among: model.screens.map(\.display)
        )
    }

    /// The tags, only where the profile knew at least one screen
    /// and a second screen leaves a number to keep.
    private func tag(_ screen: NewScreenSetupScreen) -> String? {
        guard let name = model.picked, model.screens.count > 1,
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

    /// One sentence per screen that also shows another number's
    /// Spaces (#3644 ▸ previews item 1); the tags carry what a
    /// screen keeps.
    private func captions(_ screens: [NewScreenSetupScreen]) -> [String] {
        screens.flatMap { screen in
            model.moved(onto: screen).map { group in
                NewScreenSetupWords.movedCaption(
                    screenName(screen),
                    from: group.from,
                    spaces: LocalizedList.join(group.spaces.map(\.raw))
                )
            }
        }
    }

    /// How the picture answers: a move and a swap where the chips
    /// move, what New makes under New, the one screen's whole list,
    /// else the swap alone.
    private func lastCaption(_ screens: [NewScreenSetupScreen]) -> String {
        if model.movesSpaces { return NewScreenSetupWords.movesCaption }
        // Under New the greyed picture is the pick's, and New lays
        // out the Standard left to right instead.
        if model.greysPicture { return NewScreenSetupWords.standardCaption }
        if screens.count == 1, let name = model.picked {
            return NewScreenSetupWords.oneScreenCaption(name)
        }
        return NewScreenSetupWords.pictureCaption
    }
}
