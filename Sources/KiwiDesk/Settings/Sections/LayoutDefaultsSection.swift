import KiwiDeskCore
import SwiftUI

/// Layout defaults configuration section (#678 Phase 3 turn 10).
struct LayoutDefaultsSection: View {
    @ObservedObject var model: SettingsModel
    /// The width a legacy scroller leaves (`LegacyScrollerGutter`).
    @State private var scrollerBound: CGFloat?

    /// Selected layout mode binding stored on navigation model (#277).
    private var selected: Binding<LayoutMode> {
        Binding(
            get: { model.nav.layoutModeTab ?? initialMode },
            set: { model.nav.layoutModeTab = $0 }
        )
    }

    var body: some View {
        ScrollView {
            SettingsPageColumn {
                pickedLayout
                everyLayout
                MaximizeCard(model: model)
            }
            .frame(maxWidth: scrollerBound ?? .infinity, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // One width whether a pick's card scrolls or fits, so the
        // strip and the rows hold still across picks (#3503).
        .legacyScrollerGutter($scrollerBound)
        // Land on the most-used layout, then leave the selection
        // alone — latched by writing the model once, or `selected`
        // would keep re-deriving `initialMode` and adding a space
        // elsewhere could move this page under the user. Cleared
        // by `SettingsNavigation.resetSurfaces()` per visit.
        .onAppear {
            if model.nav.layoutModeTab == nil {
                model.nav.layoutModeTab = initialMode
            }
        }
    }

    /// Profile's most used layout mode (`LayoutUsage.mostUsed`).
    private var initialMode: LayoutMode {
        LayoutUsage.mostUsed(in: model.config)
    }

    /// The strip over the card of the layout it picks: one page item,
    /// so a search hit on the layout shows both (#4152 ▸ lane 7). The
    /// strip's own scroller room is the gap between them.
    private var pickedLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            LayoutStrip(model: model, selection: selected)
            LayoutCard(model: model, mode: selected.wrappedValue)
                .id(selected.wrappedValue)
        }
        .hoistsNestedRevealAnchors()
    }

    /// The page's second half, its heading over the first of the two
    /// cards that hold for every layout.
    private var everyLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsGroupHeader(
                L("layout_defaults.every_layout", "Every layout")
            )
            minSizeSection
        }
        .padding(.top, Self.halfGap)
    }

    /// Added to the column's own spacing between the two halves.
    private static let halfGap: CGFloat = 12

    /// Global minimum window size setting section.
    private var minSizeSection: some View {
        SettingsSection(
            SettingsCatalog.layoutDefaults.minWindowSize,
            caption: L(
                "layout_defaults.min_size.caption",
                "Windows never tile smaller than this. Set a layout "
                    + "apart under %1$@.",
                MinWindowSizeRows.perLayout
            )
        ) {
            ForEach(LayoutDefaultsRowOrder.general, id: \.id) {
                key in
                generalRow(key)
            }
        }
    }

    @ViewBuilder
    private func generalRow(_ key: SettingKey) -> some View {
        switch key {
        case .behaviour(.minWindowSize):
            MinWindowSizeRows(model: model)
        case .behaviour(let follower)
        where MinSizeText.followers.contains(follower):
            // Drawn by the master's drawer above.
            EmptyView()
        default:
            let _ = assertionFailure(
                "unrendered Layout Defaults general row: \(key.id)"
            )
            EmptyView()
        }
    }
}
