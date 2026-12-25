import KiwiDeskCore
import SwiftUI

/// Shortcuts settings section, rendered FROM the census (#68,
/// #678): the census owns placement, `ShortcutsRowOrder` display
/// order, `ShortcutsFamilyRows` the family→rows expansion —
/// `ShortcutsCensusRenderTests` pins all three. The Inactive
/// shortcuts card is deliberately NOT censused: its rows are
/// instances of families already placed, so the card is
/// hand-mounted and the guard states why it holds no keys.
/// Single active recorder (#33), duplicate blocking (#34), live
/// conflict detection (#35).
struct ShortcutsSection: View {
    @Environment(\.kiwiDeskReduceMotion)
    var reduceMotion
    @ObservedObject var model: SettingsModel
    @State var advancedExpanded = false
    /// `@State`, never an observed object: the body must not
    /// subscribe to the reading only the bar draws (#1520).
    @State var jumpTracker = ShortcutsJumpTracker()
    /// The rows a live filter holds (#4152); not observed either.
    @State var filterHold = ShortcutsFilterHold()
    @State var filterAnnouncement: DispatchWorkItem?
    @FocusState var filterFocused: Bool
    /// Bumped by Add binding, whose row lands at the page's end.
    @State var luaAdded = 0
    @State var rowScroll: ShortcutRowScroll?
    /// Set once a scroll targets a row no part is known to hold —
    /// the recorder's, or a reveal's through `nav` — and the page then
    /// builds every part, as before #3060.
    @State var buildsWholePage = false
    @State private var endScroll: Task<Void, Never>?
    @State var targetScroll: Task<Void, Never>?
    /// The widest the page lays out under a legacy scroller (#3491).
    @State var scrollerBound: CGFloat?
    @StateObject var coordinator =
        RecorderCoordinator(scrollsInPlace: true)

    /// The selected layer lives on `nav` rather than here
    /// (#1127): a landing and `shortcutsLayerBindings` read it from
    /// the model.
    /// Cleared per visit by `SettingsNavigation.resetSurfaces()`.
    var selection: Binding<String> {
        Binding(
            get: { selected },
            set: { model.pickShortcutsLayer($0) }
        )
    }

    var selected: String {
        model.nav.shortcutsLayerSelection
    }

    /// The part shown (#3184), on `nav` like the layer.
    var segment: ShortcutsSegment {
        model.nav.shortcutsSegmentSelection
    }

    var body: some View {
        // Once per pass: every group reads it (#3060).
        let expander = self.expander
        let filter = self.filter(expander)
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                ShortcutsLayerStrip(model: model)
                topLine(proxy)
                if segment == .builtIn {
                    jumpBar(proxy, expander: expander, filter: filter)
                }
                page(expander, filter: filter, proxy: proxy)
            }
            // One block: the lazy list builds its parts as they
            // scroll in, and those never move (#4152 ▸ Ruling 7).
            .arrivalStep(0)
            // A container, so the pane's title names it rather
            // than renaming every chip beneath (#812).
            .accessibilityElement(children: .contain)
            .onChange(of: coordinator.scrollTarget) {
                _,
                target in
                guard let target else { return }
                coordinator.scrollTarget = nil
                scroll(to: target, proxy: proxy, expander: expander)
            }
            .onChange(of: luaAdded) { _, _ in
                scrollToEnd(proxy)
            }
            .onChange(of: rowScroll) { _, now in hold(now, proxy) }
        }
        .editsPickedLayer(of: model, with: coordinator)
        .onAppear {
            coordinator.segmentHolding = { [model] anchor in
                model.shortcutsSegment(holding: anchor)
            }
            takeWholePageRequest()
        }
        // Here rather than on the drawer, which the lazy stack builds
        // only when it is scrolled to (#3060).
        .onAppear {
            let gates = ShortcutsGates(config: model.config)
            if gates.luaBindingsExist(in: selected) {
                advancedExpanded = true
            }
        }
        .onChange(of: model.nav.shortcutsWholePage) { _, _ in
            takeWholePageRequest()
        }
        .onChange(of: filter) { _, now in announce(now) }
        .onDisappear {
            model.shortcutsPage.built = []
            model.shortcutsPage.drawers.forget()
            model.nav.shortcutsFilter = ""
            model.nav.openRow = nil
            filterAnnouncement?.cancel()
        }
    }

    /// The page's bottom edge, padding included.
    static let pageEnd = "shortcuts.page_end"
    /// The page's top edge: always laid out, unlike a part that may
    /// draw nothing, so a segment pick can open there (#3184).
    static let pageTop = "shortcuts.page_top"

    /// Scrolls to the page's end, then again un-animated once the
    /// appended row is laid out — a yield does not promise layout
    /// (`SettingsView.reveal`).
    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        endScroll?.cancel()
        endScroll = Task { @MainActor in
            await Task.yield()
            withAnimation(
                reduceMotion
                    ? nil
                    : .easeInOut(duration: SettingsReveal.scroll)
            ) { proxy.scrollTo(Self.pageEnd, anchor: .bottom) }
            try? await Task.sleep(
                nanoseconds: SettingsReveal.nanoseconds(
                    SettingsReveal.scroll + SettingsReveal.settle
                )
            )
            guard !Task.isCancelled else { return }
            proxy.scrollTo(Self.pageEnd, anchor: .bottom)
        }
    }

    private var layerIndex: Int {
        model.config.layers.firstIndex {
            $0.name == selected
        } ?? 0
    }

    var bindingsBinding: Binding<[KeyBinding]> {
        Binding(
            get: { model.config.layers[layerIndex].bindings },
            set: {
                model.config.layers[layerIndex].bindings = $0
            }
        )
    }

    /// One lazily built child per `ShortcutsPagePart` of the part
    /// shown, so a visit builds the parts on screen rather than
    /// every row (#3060, #3184). Rows appear as a list's rows do,
    /// with no motion of their own (owner ruling on #3060).
    func page(
        _ expander: ShortcutsFamilyRows,
        filter: ShortcutsFilter,
        proxy: ScrollViewProxy
    ) -> some View {
        let segment = self.segment
        let parts = ShortcutsPagePart.parts(in: segment)
            .filter(filter.shows)
        return ScrollView {
            stack {
                ForEach(parts) { part in
                    // `ShortcutsPageState` states the set's contract.
                    ruled(part, among: parts) {
                        self.part(part, expander: expander)
                    }
                    .onAppear {
                        model.shortcutsPage.built.insert(part)
                    }
                    .onDisappear {
                        model.shortcutsPage.built.remove(part)
                    }
                }
                if filter.isLive { filterFooter(filter, proxy: proxy) }
            }
            .padding(.horizontal, SettingsMetrics.paneInset)
            .frame(maxWidth: scrollerBound ?? .infinity, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .settingsPageBottom()
            .overlay(alignment: .bottom) {
                Color.clear.frame(height: 1).id(Self.pageEnd)
            }
            .overlay(alignment: .top) {
                Color.clear.frame(height: 1).id(Self.pageTop)
            }
            .shortcutsJumpSlot(.content)
            .environment(\.keybindingLayerName, selected)
            .environment(\.shortcutsSegment, segment)
            .environment(\.recorderMarksOnDemand, segment == .personal)
            .environment(\.shortcutsFilter, filter)
            .environment(
                \.shortcutsDrawerMemory,
                model.shortcutsPage.drawers
            )
            // Every key well on the page stands left of the trash
            // column, a row with no trash holding its slot, so the
            // segments share one key column (#3491).
            .environment(\.keybindingReservesTrashSlot, true)
            .environment(
                \.shortcutReachWidth,
                model.shortcutReachWidth(layer: selected)
            )
            // One live read per section render (#1105), so
            // every row narrates the same verdict (#1126).
            .environment(
                \.systemShortcutState,
                model.systemShortcutState()
            )
            .recorderKeys(model)
            .environmentObject(coordinator)
        }
        // One width whether a segment scrolls or fits, so every
        // segment's keys stand in one column (#3491).
        .legacyScrollerGutter($scrollerBound)
        .shortcutsJumpSlot(.viewport)
        // The chips' groups report under their anchor ids.
        .mapsSectionFrames()
        .onPreferenceChange(ShortcutsJumpFrames.self) { frames in
            jumpTracker.slots(frames)
        }
        .onPreferenceChange(SettingsSectionFrames.self) { frames in
            jumpTracker.sections(frames)
        }
    }

    /// The part, under the page's rule where `ruledAbove(among:)` asks
    /// for one.
    @ViewBuilder private func ruled(
        _ part: ShortcutsPagePart,
        among parts: [ShortcutsPagePart],
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        if part.ruledAbove(among: parts) {
            VStack(alignment: .leading, spacing: 16) {
                SettingsTheme.hairlineSubtle
                    .frame(height: 1)
                    .accessibilityHidden(true)
                content()
            }
        } else {
            content()
        }
    }

    /// Lazy, until a scroll needs a row no part is known to hold.
    @ViewBuilder private func stack(
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        if buildsWholePage {
            VStack(alignment: .leading, spacing: 16, content: content)
        } else {
            LazyVStack(alignment: .leading, spacing: 16, content: content)
        }
    }

    @ViewBuilder private func part(
        _ part: ShortcutsPagePart,
        expander: ShortcutsFamilyRows
    ) -> some View {
        switch part {
        case .conflictBanner:
            KeybindingConflictBanner(model: model)
        // Above the layer header, set off by the page's rule, so
        // nothing in it reads as per-layer (#1726, #1520; amending
        // the 2026-08-04 ruling that the layers card leads).
        case .modifierKeys:
            ModifierKeysCard(model: model)
        case .layers:
            LayersCard(
                model: model,
                bindings: bindingsBinding,
                selected: selection,
                expander: expander
            )
        case .appleShortcuts:
            AppleShortcutsCard(model: model, bindings: bindingsBinding)
        case .keySequences:
            KeySequencesCard(
                model: model,
                bindings: bindingsBinding,
                expander: expander,
                onScroll: { rowScroll = $0 }
            )
        case .defaultShortcuts:
            DefaultShortcutsRow(model: model, selected: selection)
        case .showHide, .focus, .moveWindows, .macosDesktops, .layout,
            .sizeFloat, .pocket, .openApplications:
            actionGroup(part, expander: expander)
        case .inactive:
            // Orphaned space-targeting rows (#92).
            OrphanedShortcutsGroup(
                model: model,
                bindings: bindingsBinding,
                spaces: expander.liveSpaces,
                layers: model.config.layers.map(\.name),
                lineups: model.shortcutLineups.map(\.name)
            )
        case .luaBindings:
            luaDrawer
        }
    }

    /// Personal's one collapsible section: shut until a layer
    /// carries a Lua binding, then open on arrival — never swapped
    /// for an open card (#1125, #2654; `docs/design-decisions.md` ▸
    /// One page, three parts).
    private var luaDrawer: some View {
        SettingsCollapsibleSection(
            SettingsCatalog.shortcuts.luaBindings,
            isExpanded: $advancedExpanded,
            summary: luaSummary,
            onToggle: { if !$0 { model.closeLuaBindingWell() } }
        ) {
            VStack(alignment: .leading, spacing: 8) {
                ActionsListLink()
                AdvancedLuaGroup(
                    model: model,
                    bindings: bindingsBinding,
                    onAdd: { luaAdded += 1 },
                    onScroll: { rowScroll = $0 }
                )
            }
        }
        // A fold not clicked. Too late for a value being typed: a
        // commit posted in `onChange` arrives after it returns.
        .onChange(of: advancedExpanded) { _, open in
            if !open { model.closeLuaBindingWell() }
        }
        .filteredDrawer(
            SettingsCatalog.shortcuts.luaBindings.control.id,
            isExpanded: $advancedExpanded,
            atRest: false
        )
    }
}
