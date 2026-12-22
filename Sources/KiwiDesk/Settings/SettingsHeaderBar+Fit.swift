import KiwiDeskCore
import SwiftUI

/// Advanced's title row and how it gives way in a narrow column
/// (#4152 ▸ 2b, header squeeze): the summary wraps, the profile
/// name shortens to `nameFloor`, the chip drops under the summary,
/// the title steps down a size, and last the title truncates. The
/// Simple | Advanced switch never moves and the chip keeps a name.
extension SettingsHeaderBar {
    /// The least of the profile's name the chip shows.
    static let nameFloor: CGFloat = 96

    /// The rungs, widest first. Each candidate is its own static
    /// child, so their ids never collide (gui-swiftui.md).
    var advancedTitleRow: some View {
        ViewThatFits(in: .horizontal) {
            inline(nameCap: nil)
            inline(nameCap: Self.nameFloor)
            stacked(font: Self.titleFont)
            stacked(font: Self.smallTitleFont)
            stacked(font: Self.smallTitleFont, truncates: true)
        }
    }

    static let titleFont = Font.system(size: 22, weight: .bold)
    static let smallTitleFont = Font.title2.weight(.bold)

    private func inline(nameCap: CGFloat?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                title(Self.titleFont, truncates: false)
                summary
            }
            .layoutPriority(1)
            Spacer(minLength: 12)
            if destination.showsProfileContext {
                // Whole beside the title, or capped: never squeezed.
                profileChip(nameCap: nameCap).fixedSize()
            }
            rootSwitch
        }
    }

    /// Under the summary the chip takes the column's width, its
    /// name shortening into it, so it asks for none of its own.
    private func stacked(
        font: Font,
        truncates: Bool = false
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                title(font, truncates: truncates)
                summary
                if destination.showsProfileContext {
                    profileChip(nameCap: nil)
                        .frame(minWidth: 0, idealWidth: 0, alignment: .leading)
                        .padding(.top, 5)
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 12)
            rootSwitch
        }
    }

    /// The last rung lets the title truncate; its whole text stays
    /// in the tooltip and is what VoiceOver reads.
    @ViewBuilder
    private func title(_ font: Font, truncates: Bool) -> some View {
        let text = Text(destination.title)
            .font(font)
            .foregroundStyle(SettingsTheme.ink)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
        if truncates {
            text.truncationMode(.tail)
                .frame(minWidth: 0, idealWidth: 0, alignment: .leading)
                .help(destination.title)
        } else {
            text.fixedSize()
        }
    }

    /// The summary asks for no width of its own: it wraps into the
    /// room the row leaves.
    private var summary: some View {
        PageSummaryLine(model: model, destination: destination)
            .frame(
                minWidth: 0,
                idealWidth: 0,
                maxWidth: .infinity,
                alignment: .leading
            )
    }

    /// Every page is Advanced's, so it carries the switch too
    /// (#2737 ruling 1); the Lua editor is neither root.
    @ViewBuilder private var rootSwitch: some View {
        if !model.editingLua {
            SettingsRootSwitch(model: model).fixedSize()
        }
    }

    /// Profile edit target dropdown chip (#18, #1393), the whole
    /// chip its menu's hit area.
    private func profileChip(nameCap: CGFloat?) -> some View {
        ProfileEditTargetMenu(model: model, nameCap: nameCap)
    }
}
