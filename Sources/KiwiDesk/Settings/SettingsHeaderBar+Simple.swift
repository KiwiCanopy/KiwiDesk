import AppKit
import KiwiDeskCore
import SwiftUI

/// Simple's title row (#2737): the edited profile's name, the
/// screen count and what Simple hides, then the switch's room. No search
/// and no profile selector — every way into Advanced is named.
extension SettingsHeaderBar {
    /// Simple draws no sidebar, so its row clears the window's
    /// buttons itself, inside the bar's gutter.
    static let trafficLightInset: CGFloat =
        SettingsWindowButtons.trailing + buttonAir - gutter
    /// The bar's own leading padding, and the air left past the
    /// window's buttons.
    static let gutter: CGFloat = 16
    static let buttonAir: CGFloat = 21
    /// The bar's top padding, the switch's too.
    static let topInset: CGFloat = 16
    /// Both roots' blocks at rest, a title over a one-line summary,
    /// so the page under them keeps its place across a switch
    /// (#4152 ▸ Ruling 7).
    static let minHeight: CGFloat = 78

    var simpleTitleRow: some View {
        HStack(alignment: .top, spacing: 12) {
            // The app's mark opens Simple's title.
            if let mark = BrandAssets.appMark {
                Image(nsImage: mark)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(model.editTargetTitle)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(SettingsTheme.ink)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if let line = SimpleHeaderSubtitle.line(
                    screenCount: model.displays.count,
                    hidden: model.simpleHiddenCounts
                ) {
                    simpleSubtitle(line)
                }
            }
            Spacer(minLength: 12)
            SettingsRootSwitch.Room(model: model)
        }
        .padding(.leading, SettingsHeaderBar.trafficLightInset)
    }

    @ViewBuilder private func simpleSubtitle(_ line: String) -> some View {
        if line.contains(CrossReferenceRow.linkSlot) {
            let (leading, trailing) = CrossReferenceRow.split(line)
            LinkedCaption(
                leading: leading,
                linkTitle: SettingsRootSwitch.advancedTitle,
                trailing: trailing,
                navigate: { model.openAdvanced() },
                pointSize: NSFont.preferredFont(
                    forTextStyle: .subheadline
                ).pointSize
            )
        } else {
            Text(line)
                .font(.subheadline)
                .foregroundStyle(SettingsTheme.ink2)
        }
    }
}
