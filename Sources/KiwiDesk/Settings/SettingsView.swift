import AppKit
import KiwiDeskCore
import SwiftUI

/// Settings shell: Advanced's sidebar beside its page, or Simple
/// (#678, #4152 ▸ Rulings 1 and 6).
struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    /// One open of About per request (#1536, #843).
    @State private var aboutRequest: AboutRequest?
    /// Scroll and flash task for pending reveal, held so a second
    /// search click supersedes the first instead of overlapping.
    @State var revealTask: Task<Void, Never>?
    /// Whether the user opened the preview card this mount; false
    /// offers "Show preview" (#1854, `DetailPanelTests`).
    @State var previewShown = false
    /// The first-run banner, read once per mount (#1019).
    @State var firstRunVisible = false
    /// Arrival destination: the pane the raise below focuses, and
    /// the one element that is also the area's named target
    /// (#996). Non-private — `contentColumn` is in an extension.
    @FocusState var contentFocused: Bool
    @Environment(\.accessibilityReduceMotion)
    var reduceMotion

    /// Whether current destination supports detail panel.
    var panelOffered: Bool {
        // Simple draws each Space as its own preview (#2777).
        !model.showsSimple
            && SettingsDetailPanelOffer.offers(model.destination)
            && !model.editingLua
    }

    /// Which branch the content shows.
    var shellBranch: ShellMotion.Branch {
        model.showsSimple ? .simple : .advanced
    }

    var body: some View {
        // The ONE measurement: every responsive verdict below
        // derives from the class this hands down, so no site
        // compares a width of its own (17a).
        GeometryReader { geo in
            let window = geo.size.width
            let width = SettingsWidthClass.of(
                column: SettingsWidthClass.column(window: window)
            )
            shell(width, rail: SettingsWidthClass.drawsRail(window: window))
                .environment(\.settingsWidth, width)
                // Re-docking retires the per-mount answer — a
                // "not now" must not outlive the band it was given
                // in (architecture review, 2026-08-11).
                .onChange(of: width) { _, now in
                    if now.docksPanel { previewShown = false }
                }
        }
        .frame(
            minWidth: SettingsWidthClass.minimum,
            minHeight: SettingsWidthClass.minimumHeight
        )
        // Set ONCE at the root so no control can opt out (owner
        // ruled full kiwi, 2026-08-04); above the `editingLua`
        // branch so both arms carry it.
        .tint(SettingsTheme.accent)
        // ⌘S and the fields' commit scope, on the root so they
        // hold with the footer gone (#2584).
        .background(KeyboardSaveButton(model: model))
        .environment(\.settingsCommitScope, ObjectIdentifier(model))
        // About (#1536) is hosted by the shell, whose identity
        // outlives Home's reflow (`SheetPresentationSeamTests`).
        .environment(\.openAbout) { aboutRequest = AboutRequest() }
        .sheet(item: $aboutRequest) { _ in
            AboutSheet(
                store: model.updater.updates,
                check: { model.updater.checkForUpdates() }
            ) { aboutRequest = nil }
        }
        // The sync sheet (#2450) is the shell's: the footer that
        // asks for it reflows between two mounts at 900 pt.
        .sheet(item: $model.sync.review) { review in
            SyncReviewSheet(
                review: review,
                saveLabel: model.primarySaveLabel,
                onSave: { model.answerSyncReview($0) },
                onCancel: { model.cancelSyncReview() }
            )
        }
        // The one discard dialog (#515), hosted above the
        // `editingLua` branch: `chrome` is instantiated per arm
        // and two gated actions flip `editingLua`, so a dialog
        // hosted there is torn down by its own confirm button.
        .discardConfirmation(model: model)
        // Two repairs on two signals, deliberately unmerged:
        // reachability keys on the live↔stored transition, the
        // mode tab on the target — stored A → stored B leaves the
        // boolean true. The page must never be one the sidebar
        // just hid (#18); its first row is the repair target.
        .onChange(of: model.editingStoredProfile) { _, editing in
            let landing = SettingsSidebarOrder.landing(
                model.destination,
                editingStoredProfile: editing
            )
            if landing != model.destination {
                model.destination = landing
            }
        }
        .onChange(of: model.target) { _, _ in
            // A different profile means a different most-used
            // mode, so the tab re-derives (#277).
            model.nav.resetSurfaces()
        }
        // The #326 "Edit in Settings…" deep link or a #277 search
        // hit, guarded by the same #18 reachability filter as
        // every other nav path.
        .onChange(of: model.nav.pendingReveal) { _, request in
            apply(request)
        }
        .onAppear { apply(model.nav.pendingReveal) }
        .onChange(of: model.destination) { _, _ in
            previewShown = false
        }
        // Bars reopens on All screens (#3612).
        .onChange(of: model.destination) { old, _ in
            if old == .bars { model.nav.barsScope = nil }
        }
        // The card is per mount, and a root switch is a navigation.
        .onChange(of: model.showsSimple) { _, _ in
            previewShown = false
        }
        // The Mac Checklist's one read (#1365), at the shell so
        // the Home card and the section count the same snapshot:
        // on appear, and whenever the window comes back forward
        // from System Settings (`HomeSurfacingTests`).
        .onAppear {
            model.refreshMacChecklist()
            model.refreshScreenOffer()
            firstRunVisible = HomeFirstRunState.shouldShow(
                model.preferences
            )
            // Warm icon cache for ruled apps (#786).
            AppIconCache.shared.warm()
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSApplication.didBecomeActiveNotification
            )
        ) { _ in
            model.refreshMacChecklist()
            model.refreshScreenOffer()
        }
        // The boxed-in offer reads the live arrangement (#2756).
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSApplication.didChangeScreenParametersNotification
            )
        ) { _ in model.refreshScreenOffer() }
        .screenShiftAlert(model)
        // The window keeps macOS's setting, live (#3252): last, so
        // every sheet and alert above sits under it.
        .environment(\.kiwiDeskReduceMotion, reduceMotion)
    }

    @ViewBuilder private func shell(
        _ width: SettingsWidthClass,
        rail: Bool
    ) -> some View {
        if model.editingLua {
            chrome(width) { LuaEditorTab(model: model) }
        } else {
            structuredShell(width, rail: rail)
        }
    }

    /// Advanced's sidebar beside the page column (header, page,
    /// save surface), or Simple across the window (#297, #4152).
    private func structuredShell(
        _ width: SettingsWidthClass,
        rail: Bool
    ) -> some View {
        HStack(spacing: 0) {
            if !model.showsSimple {
                SettingsSidebar(model: model, rail: rail)
                    .frame(
                        width: (rail
                            ? SettingsWidthClass.railSpan
                            : SettingsWidthClass.sidebarSpan)
                            - 2 * SettingsWidthClass.sidebarInset
                    )
                    .padding(SettingsWidthClass.sidebarInset)
                    .zIndex(1)
                    .transition(sidebarTransition)
            }
            chrome(width) {
                Group {
                    if model.showsSimple {
                        SimpleScreen(model: model)
                            .transition(simpleTransition)
                    } else {
                        detailPane(width)
                            .transition(pageTransition)
                    }
                }
            }
        }
        // One gated spring on the root swap alone: a page to a page
        // swaps unanimated (#2737).
        .animation(
            reduceMotion ? nil : ShellMotion.spring,
            value: shellBranch
        )
        .background(SettingsTheme.page)
        .frame(maxWidth: .infinity)
        // The sidebar's search panel clamps to the window's width.
        .coordinateSpace(.named(SearchPanelRoom.headerSpace))
        .ignoresSafeArea(.container, edges: .top)
        // Stated by the SHELL, which outlives both branches, and
        // only where the platform would have moved focus itself
        // (#996, #991). Keyed on the VALUE, or an area→area
        // navigation states nothing (#998).
        .onChange(of: model.destination) { _, _ in
            if model.nav.navigationMovesFocus {
                contentFocused = true
            }
        }
        // The What's new trail's Next and × (#2038): focus to the
        // landed control's pane while one is drawn, else the
        // window's default — the banner they remove cannot hold it.
        .onChange(of: model.nav.trailFocusRequest) { _, _ in
            if model.nav.navigationMovesFocus {
                contentFocused = true
            }
        }
        .environment(\.settingsNavigate) { destination in
            // Third #18 enforcement point beside the sidebar's offer
            // filter and the onChange repair, which only fires on
            // editing-flag transitions: links refuse only what the
            // stored-profile axis hides (#2690).
            guard
                destination.isReachable(
                    editingStoredProfile:
                        model.editingStoredProfile
                )
            else { return }
            model.navigate(to: destination)
        }
        .environment(\.settingsLand) { anchor in
            model.land(on: anchor)
        }
    }
}
