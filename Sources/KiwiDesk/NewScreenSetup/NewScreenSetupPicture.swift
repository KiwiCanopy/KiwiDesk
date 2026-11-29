import KiwiDeskCore
import SwiftUI

/// The connected screens as the picked profile numbers them
/// (#3648): placed as they stand on the desk, each with its number
/// large, its Screen N pop-up, the Spaces that number brings and,
/// where the profile knew a screen, whether it keeps its number.
/// Redrawn when the pick changes.
struct NewScreenSetupPicture: View {
    @ObservedObject var model: NewScreenSetupModel
    static let height: CGFloat = 170

    var body: some View {
        let screens = model.screens
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let rects = Self.fit(
                    screens.map(\.display.frame),
                    in: proxy.size
                )
                ZStack(alignment: .topLeading) {
                    ForEach(Array(screens.enumerated()), id: \.element.id) {
                        index,
                        screen in
                        card(screen, count: screens.count)
                            .frame(
                                width: rects[index].width,
                                height: rects[index].height
                            )
                            .offset(x: rects[index].minX, y: rects[index].minY)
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
        count: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(screen.number)")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .accessibilityHidden(true)
                UpdatePopUp(
                    label: NewScreenSetupWords.numberLabel(
                        screenName(screen)
                    ),
                    selection: Binding(
                        get: { screen.number },
                        set: {
                            model.setNumber(
                                $0,
                                forScreenNumbered: screen.number
                            )
                        }
                    ),
                    options: (1...max(count, 1)).map {
                        (ScreenNumberBadge.face($0), $0)
                    }
                )
            }
            Text(screenName(screen))
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(screen.spaces.map(\.description).joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(2)
            Spacer(minLength: 0)
            if let tag = tag(screen) {
                Text(tag)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .background(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(SettingsTheme.hairline)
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

    /// `frames` (AppKit, y up) scaled into `size`, y flipped,
    /// centred, with a small gap between neighbours.
    static func fit(_ frames: [CGRect], in size: CGSize) -> [CGRect] {
        guard let first = frames.first, size.width > 0 else {
            return frames.map { _ in .zero }
        }
        let bounds = frames.dropFirst().reduce(first) { $0.union($1) }
        let scale = min(
            size.width / max(bounds.width, 1),
            size.height / max(bounds.height, 1)
        )
        let drawn = CGSize(
            width: bounds.width * scale,
            height: bounds.height * scale
        )
        let origin = CGPoint(
            x: (size.width - drawn.width) / 2,
            y: (size.height - drawn.height) / 2
        )
        return frames.map { frame in
            CGRect(
                x: origin.x + (frame.minX - bounds.minX) * scale,
                y: origin.y + (bounds.maxY - frame.maxY) * scale,
                width: frame.width * scale,
                height: frame.height * scale
            )
            .insetBy(dx: 3, dy: 3)
        }
    }
}
