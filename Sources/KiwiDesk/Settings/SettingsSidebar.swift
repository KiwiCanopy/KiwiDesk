import KiwiDeskCore
import SwiftUI

/// Advanced's navigator (#4152 ▸ Rulings 1, 2 and 6): a floating
/// panel of pages, search at its top; below the rail breakpoint an
/// icon rail whose search opens in a popover.
struct SettingsSidebar: View {
    @ObservedObject var model: SettingsModel
    let rail: Bool

    /// The window's buttons sit 20 pt from its top edge, where
    /// AppKit puts them; the panel's content starts below them.
    static let buttonClearance: CGFloat = 44
    static let radius: CGFloat = 16
    static let clusterGap: CGFloat = 10

    @State private var searchExpanded = false
    @State private var railSearch = false
    @Environment(\.accessibilityReduceTransparency)
    private var reduceTransparency

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: Self.buttonClearance)
            searchEntry
                .padding(.horizontal, rail ? 0 : 10)
                .padding(.bottom, 8)
                .zIndex(1)
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(groups, id: \.title) { group($0) }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .glassChrome(
            in: shape,
            enabled: true,
            variant: .regular,
            tint: nil,
            fallback: AnyShapeStyle(SettingsTheme.card)
        )
        .overlay { shape.stroke(SettingsTheme.hairline) }
        .shadow(
            color: .black.opacity(reduceTransparency ? 0.10 : 0),
            radius: 10,
            y: 2
        )
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
    }

    private var groups: [SettingsSidebarOrder.Group] {
        SettingsSidebarOrder.offered(
            editingStoredProfile: model.editingStoredProfile
        )
    }

    @ViewBuilder
    private func group(_ group: SettingsSidebarOrder.Group) -> some View {
        heading(group.title)
        ForEach(group.clusters.indices, id: \.self) { index in
            VStack(alignment: .leading, spacing: 2) {
                if index > 0 {
                    Color.clear.frame(height: Self.clusterGap)
                }
                ForEach(group.clusters[index]) { destination in
                    SettingsSidebarRow(
                        destination: destination,
                        selected: model.destination == destination,
                        rail: rail
                    ) { model.navigate(to: destination) }
                }
            }
        }
    }

    /// A group's title; in the rail, a hairline stands for it.
    @ViewBuilder
    private func heading(_ title: SettingsSidebarGroupTitle) -> some View {
        if rail {
            SettingsTheme.hairlineSubtle
                .frame(height: 1)
                .padding(.vertical, 6)
                .padding(.horizontal, 6)
        } else {
            Text(title.text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(SettingsTheme.ink2)
                .padding(.leading, 8)
                .padding(.top, 10)
                .padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private var searchEntry: some View {
        if rail {
            railSearchButton
        } else {
            search { _ in }
        }
    }

    private func search(
        then close: @escaping (SettingsAnchor) -> Void
    ) -> some View {
        HeaderSearch(
            expanded: rail ? .constant(true) : $searchExpanded,
            context: searchContext,
            value: { [weak model] key in model?.searchValue(for: key) },
            reveal: {
                close($0)
                model.nav.pendingReveal = $0
            }
        )
        .environment(\.settingsWidth, .wide)
        // A navigation clears the query and shuts the panel.
        .id(model.destination)
    }

    /// The rail's search: a glyph, ⌘K included, whose popover holds
    /// the field and its results.
    private var railSearchButton: some View {
        Button {
            railSearch = true
        } label: {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SettingsTheme.ink2)
                .frame(width: 44, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("k", modifiers: .command)
        .iconButtonAffordance(L("search.placeholder", "Search"))
        .frame(maxWidth: .infinity)
        .popover(isPresented: $railSearch, arrowEdge: .trailing) {
            search { _ in railSearch = false }
                .padding(10)
                .frame(width: 420, height: 440, alignment: .top)
                .coordinateSpace(.named(SearchPanelRoom.headerSpace))
                .settingsPopoverChrome()
        }
    }

    /// Built from state already in memory — nothing on the search
    /// path touches AX, the session or the filesystem (#805).
    var searchContext: SettingsSearchContext {
        SettingsSearchContext(
            reach: model.desktopCapability,
            editingStoredProfile: model.editingStoredProfile,
            spaces: model.config.spaces.map(\.raw),
            profiles: model.profiles.summaries.map(\.name),
            appRules: SpaceRuleRows.apps(model.config).sorted(),
            palettes: model.userPalettes.map(\.name)
        )
    }
}
