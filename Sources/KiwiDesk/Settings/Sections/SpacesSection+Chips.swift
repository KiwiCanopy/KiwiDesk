import KiwiDeskCore
import SwiftUI

/// The Space rows' chips and the columns they leave (`SpaceRowFit`).
extension SpacesSection {
    /// A row plate's width on the page.
    private var rowWidth: CGFloat? {
        (scrollerBound ?? pageWidth).map {
            $0 - 2 * SettingsMetrics.paneInset
                - 2 * SettingsMetrics.sectionPlateInset
        }
    }

    var rowColumns: SpaceRowColumns {
        let live = model.editingStoredProfile ? [] : model.liveOnlySpaces
        return SpaceRowFit(
            chips: model.config.spaces.map(chipLabels)
                + live.map { [LiveOnlySpaceChip.label($0.kind)] }
        )
        .columns(in: rowWidth)
    }

    /// What `chips` draws for `space`, as text.
    func chipLabels(_ space: SpaceID) -> [String] {
        var labels: [String] = []
        if model.config.fallbackSpace == space {
            labels.append(Self.fallbackLabel)
        }
        switch model.spacePinBadge(space) {
        case .none: break
        case .pinned(let screen): labels.append(screen)
        case .offline: labels.append(model.offlinePinLabel(space))
        }
        return labels
    }

    static var fallbackLabel: String {
        L("spaces.fallback_badge", "Fallback")
    }

    @ViewBuilder func chips(_ space: SpaceID) -> some View {
        if model.config.fallbackSpace == space {
            BadgeChip(label: Self.fallbackLabel)
                .help(
                    L(
                        "spaces.fallback_badge.help",
                        "Windows from a removed Space "
                            + "land here when you switch "
                            + "profiles."
                    )
                )
        }
        SpacePinChip(model: model, space: space)
    }
}

extension View {
    /// Chips under a Space row's name, where its line holds none.
    func underSpaceName(_ columns: SpaceRowColumns) -> some View {
        padding(.leading, columns.nameInset)
    }
}
