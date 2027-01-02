import SwiftUI

/// Settings drawer with search reveal anchoring and auto-expansion (#277).
///
/// Anchors via `SettingsReveal`, auto-expanding when an interior
/// child is targeted (#610).
struct SettingsDisclosure<Content: View, Accessory: View>: View {
    /// Container chrome variant (`SettingsDisclosureSizeTests`, #1021).
    enum Chrome {
        /// Inside a section card under a hairline rule.
        case inline
        /// Inside a section card, under the master row it details:
        /// no rule, since a rule marks a new topic.
        case attached
        /// Standalone card with background and padding.
        case card
        /// A behaviour card's options (#4152 ▸ Ruling 9): under a
        /// hairline like `.inline`, its summary right after the
        /// title.
        case behaviour
    }

    private let control: SettingsControl
    private let drawer: any AnySettingsDrawer
    private let chrome: Chrome
    /// Hoists scroll anchor to enclosing section top (#610).
    private let scrollHoisted: Bool
    private let externalExpansion: Binding<Bool>?
    @State private var internalExpansion = false
    /// Summary phrase displayed while collapsed (#1028).
    private let summary: String?
    /// Held open by what it shows (#1948): the chevron greys, and
    /// the drawer stays open once released, or it would close under
    /// the pointer whose drag released it (#4386).
    private let locked: Bool
    @ViewBuilder private let content: () -> Content
    @ViewBuilder private let accessory: () -> Accessory
    @Environment(\.settingsRevealTarget)
    private var revealTarget
    @Environment(\.isInsideDependentWell)
    private var insideWell

    init<Children>(
        _ drawer: SettingsDrawer<Children>,
        chrome: Chrome = .inline,
        isExpanded: Binding<Bool>? = nil,
        scrollHoisted: Bool = false,
        summary: String? = nil,
        locked: Bool = false,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) {
        self.locked = locked
        self.control = drawer.control
        self.drawer = drawer
        self.chrome = chrome
        self.scrollHoisted = scrollHoisted
        self.summary = summary
        self.externalExpansion = isExpanded
        self.content = content
        self.accessory = accessory
    }

    init<Children>(
        _ drawer: SettingsDrawer<Children>,
        chrome: Chrome = .inline,
        isExpanded: Binding<Bool>? = nil,
        scrollHoisted: Bool = false,
        summary: String? = nil,
        locked: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) where Accessory == EmptyView {
        self.init(
            drawer,
            chrome: chrome,
            isExpanded: isExpanded,
            scrollHoisted: scrollHoisted,
            summary: summary,
            locked: locked,
            content: content,
            accessory: { EmptyView() }
        )
    }

    var body: some View {
        switch chrome {
        case .inline, .attached, .behaviour:
            if scrollHoisted {
                inlineBody.preference(
                    key: HoistedRevealAnchorsKey.self,
                    value: [control]
                )
            } else {
                inlineBody.searchAnchorCard(control)
            }
        case .card:
            group
                .padding(12)
                .background(
                    RoundedRectangle(
                        cornerRadius: SettingsTheme.sectionRadius
                    )
                    .fill(SettingsTheme.card)
                    .overlay(
                        RoundedRectangle(
                            cornerRadius:
                                SettingsTheme.sectionRadius
                        )
                        .strokeBorder(
                            SettingsTheme.hairline,
                            lineWidth: SettingsTheme.containerStroke
                        )
                    )
                )
                .searchAnchorCard(control)
        }
    }

    private var inlineBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            if chrome != .attached {
                SettingsTheme.hairlineSubtle.frame(height: 1)
            }
            group
        }
        .padding(.top, 4)
    }

    private var group: some View {
        DisclosureGroup(isExpanded: expansion) {
            sunken
        } label: {
            Text(control.text)
                .font(SettingsDrawerHeader.tier.weight(.semibold))
                .searchFlashHeader(control)
        }
        .disclosureGroupStyle(
            SettingsDisclosureStyle(
                summary: summary,
                locked: locked,
                summaryInline: chrome == .behaviour,
                accessory: accessory
            )
        )
        .onChange(of: revealTarget) { _, target in
            expand(revealing: target)
        }
        .onAppear { expand(revealing: revealTarget) }
        .onChange(of: locked, initial: true) { _, held in
            if held { expansion.wrappedValue = true }
        }
    }

    /// The content on its plate; a drawer inside a well is on one
    /// already and draws its rows alone (#4608).
    @ViewBuilder private var sunken: some View {
        if insideWell, chrome == .attached {
            VStack(alignment: .leading, spacing: 8) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 8) { content() }
                // Already sunken: a well here draws no plate, and the
                // controls keep the shared axis (#4152 ▸ Ruling 11).
                .wellInterior()
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .background(
                    RoundedRectangle(
                        cornerRadius:
                            SettingsTheme.disclosureRadius
                    )
                    .fill(SettingsTheme.sunken)
                    .overlay(
                        RoundedRectangle(
                            cornerRadius:
                                SettingsTheme.disclosureRadius
                        )
                        .strokeBorder(SettingsTheme.hairline)
                    )
                )
        }
    }

    private var expansion: Binding<Bool> {
        externalExpansion ?? $internalExpansion
    }

    private func expand(revealing target: String?) {
        guard drawer.shouldExpand(revealing: target) else { return }
        expansion.wrappedValue = true
    }
}
