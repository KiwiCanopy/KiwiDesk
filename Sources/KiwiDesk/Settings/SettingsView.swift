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
    /// The first-run banner, read once per mount (#1019).
    @State var firstRunVisible = false
    /// Arrival destination: the pane the raise below focuses, and
    /// the one element that is also the area's named target
    /// (#996). Non-private — `contentColumn` is in an extension.
    @FocusState var contentFocused: Bool
    @Environment(\.accessibilityReduceMotion)
    var reduceMotion

    /// Which branch the content shows.
    var shellBranch: ShellMotion.Branch {
        model.showsSimple ? .simple : .advanced
    }

    var body: some View {
        // The ONE measurement: the rail is the only thing the
        // window's width decides (#4152 ▸ Ruling 6).
        GeometryReader { geo in
            shell(
                rail: SettingsShellWidth.drawsRail(
                    window: geo.size.width
                )
            )
        }
        .frame(
            minWidth: SettingsShellWidth.minimum,
            minHeight: SettingsShellWidth.minimumHeight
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
        // outlives a page's reflow (`SheetPresentationSeamTests`).
        .environment(\.openAbout) { aboutRequest = AboutRequest() }
        .sheet(item: $aboutRequest) { _ in
            AboutSheet(
                store: model.updater.updates,
                check: { model.updater.checkForUpdates() }
            ) { aboutRequest = nil }
        }
        // The sync sheet (#2450) is the shell's, outliving the
        // floating footer that asks for it.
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
        .onChange(of: model.editingStoredProfile) { _, _ in
            model.settleLanding()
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
        // Bars reopens on All screens (#3612).
        .onChange(of: model.destination) { old, _ in
            if old == .bars { model.nav.barsScope = nil }
            if old == .layoutDefaults {
                model.nav.layoutPreviewWindows =
                    LayoutSchematic.defaultWindowCount
            }
        }
        // The Mac Checklist's one read (#1365), at the shell so
        // the page summary and the section count the same snapshot:
        // on appear, and whenever the window comes back forward
        // from System Settings (`SettingsShellSurfacingTests`).
        .onAppear {
            model.refreshMacChecklist()
            model.refreshPicturePermission()
            model.refreshScreenOffer()
            firstRunVisible = FirstRunState.shouldShow(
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
            model.refreshPicturePermission()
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

    @ViewBuilder private func shell(rail: Bool) -> some View {
        if model.editingLua {
            chrome {
                SettingsHeaderBar(model: model, root: .advanced)
            } content: {
                VStack(spacing: 0) {
                    banners
                    LuaEditorTab(model: model)
                }
            }
        } else {
            structuredShell(rail: rail)
        }
    }

    /// The two roots layered under one header, each at its own
    /// leading inset: Simple across the window, Advanced past its
    /// sidebar (#4152 ▸ Ruling 7). The sidebar is declared first, so
    /// Tab and VoiceOver reach it before the page.
    private func structuredShell(rail: Bool) -> some View {
        let span = SettingsShellWidth.span(rail: rail)
        return ZStack(alignment: .topLeading) {
            if !model.showsSimple {
                SettingsSidebar(model: model, rail: rail)
                    .frame(
                        width: rail
                            ? SettingsShellWidth.railWidth
                            : SettingsShellWidth.sidebarWidth
                    )
                    .padding(SettingsShellWidth.sidebarInset)
                    // The header's ground runs the window's width;
                    // the sidebar brings the page's own over it, and
                    // past the edge its spring overshoots.
                    .background {
                        SettingsTheme.page.padding(
                            .leading,
                            -SettingsShellWidth.sidebarInset
                        )
                    }
                    .zIndex(1)
                    .transition(ShellSidebarTransition(span: span))
            }
            chrome(inset: model.showsSimple ? 0 : span) {
                if model.showsSimple {
                    SettingsHeaderBar(model: model, root: .simple)
                        .arrivalStep(0)
                        .shellRoot(.simple)
                } else {
                    SettingsHeaderBar(model: model, root: .advanced)
                        .arrivalStep(0)
                        .padding(.leading, span)
                        .shellRoot(.advanced)
                }
            } content: {
                if model.showsSimple {
                    VStack(spacing: 0) {
                        banners.arrivalStep(0)
                        SimpleScreen(model: model)
                    }
                    .shellRoot(.simple)
                } else {
                    VStack(spacing: 0) {
                        banners.arrivalStep(0)
                        detailPane
                    }
                    .padding(.leading, span)
                    .shellRoot(.advanced)
                }
            }
        }
        .environment(\.rootArrival, model.rootArrival)
        .background(SettingsTheme.page)
        .frame(maxWidth: .infinity)
        // The sidebar's search panel clamps to the window's width.
        .searchPanelSpace()
        .ignoresSafeArea(.container, edges: .top)
        // Stated by the SHELL, which outlives both branches, and
        // only where the platform would have moved focus itself
        // (#996, #991). Keyed on the VALUE, or an area→area
        // navigation states nothing (#998).
        .onChange(of: model.destination) { _, _ in
            if model.nav.navigationMovesFocus {
                FocusSource.shared.stated()
                contentFocused = true
            }
        }
        // The What's new trail's Next and × (#2038): focus to the
        // landed control's pane while one is drawn, else the
        // window's default — the banner they remove cannot hold it.
        .onChange(of: model.nav.trailFocusRequest) { _, _ in
            if model.nav.navigationMovesFocus {
                FocusSource.shared.stated()
                contentFocused = true
            }
        }
        // `navigate(to:)` refuses a page the target hides (#18).
        .environment(\.settingsNavigate) { model.navigate(to: $0) }
        .environment(\.settingsLand) { anchor in
            model.land(on: anchor)
        }
    }
}
