import AppKit
import KiwiDeskCore
import SwiftUI

/// One seeded space, as the tour's spaces step draws it.
struct OnboardingSpaceCard: Identifiable, Equatable {
    let id: String
    let mode: LayoutMode
    /// The screen name it sits on, or nil if not connected (never in inches,
    /// which EDID lies about).
    let screen: String?
}

/// View state for the first-launch tour.
@MainActor
@Observable
final class OnboardingModel {
    /// Onboarding tour steps (#678, #828, #888, #1720, #2515).
    enum Step: Equatable, CaseIterable {
        case grant
        case spaces
        case looks
        case bars
        /// A first run's ⌘⇥ question (#3952).
        case switcher
        case keys
        /// Wherever a trackpad or a mouse has rows to teach (#3427).
        case gestures
        case done

        /// The one place closing beats are enumerated; the close seam
        /// asks `reachedEnd`, never a list of cases of its own.
        var isClosingBeat: Bool {
            switch self {
            case .grant, .spaces, .looks, .bars, .switcher: false
            case .keys, .gestures, .done: true
            }
        }
    }

    /// Current step, updated via `beginPresentation(at:)` and `advance()`
    /// (#331, #828).
    private(set) var step: Step = .grant {
        didSet {
            if step.isClosingBeat { reachedEnd = true }
            if oldValue == .spaces, step != .spaces {
                spacesPlayed = true
            }
            // The looks step paints bars the user must see; the
            // bars step shows them as the pick leaves them (#2515).
            holdBarsRevealed(step == .looks)
        }
    }
    /// What macOS grants; tiling waits for `.full` (#3930).
    var accessibilityAccess: AccessibilityAccess = .none
    var isTrusted: Bool { accessibilityAccess.allowsManaging }
    /// Whether the grant page teaches macOS 27.3's steps (#3929).
    var offersPerApp = AccessibilityAccess.offersPerApp
    /// Whether the user has asked tiling to start; a granted
    /// permission alone moves no window (#2050, `TilingConsent`).
    var hasStartedTiling = false
    /// Boot progress seeded and kept current by `AppDelegate` (#802).
    var bootPhase: BootPhase = .ready
    /// Closing card "open at login" checkbox state (#342).
    var openAtLogin = true
    /// Why this copy cannot be a login item, nil if it can; set by
    /// the wiring. A refused copy never starts ticked (#2094).
    var loginItemUnavailable: LoginItemUnavailable? {
        didSet { if loginItemUnavailable != nil { openAtLogin = false } }
    }

    /// The greyed checkbox's caption: Settings' sentence for the
    /// same refusal (#2094), nil while the copy can register.
    var loginItemReason: String? {
        loginItemUnavailable.map {
            GeneralGateHelp.sentence(for: .cannotRegister($0))
        }
    }

    /// Ordered steps for the current tour presentation (#828).
    private(set) var plannedSteps: [Step] = []

    /// Sets initial `step` and resolves `plannedSteps` for this presentation.
    func beginPresentation(at step: Step) {
        self.step = step
        spacesPlayed = false
        resetLooks()
        wallpaper.reset()
        bars.reset()
        start.reset()
        switcher.reset()
        planGestures()
        plannedSteps = OnboardingEntry.plannedSteps(
            from: step,
            gestures: !gestureFamilies.isEmpty,
            switcher: switcher.owed()
        )
    }

    /// Whether this Mac has a trackpad, read once per presentation;
    /// a Mac without one is taught its mouse rows alone (#3427).
    var hasTrackpad: () -> Bool = { false }
    /// The Gestures step's trackpad rows, from the live bindings.
    var gestureRows: () -> [OnboardingKeyFamily] = { [] }
    /// The Gestures step's mouse rows, from the live bindings.
    var mouseGestureRows: () -> [OnboardingKeyFamily] = { [] }
    /// Whether two-finger focus keeps stepping (long swipes).
    var longSwipes: () -> Bool = { true }
    /// Each device's rows this presentation teaches, read when it
    /// planned; a device with none is not offered.
    var gestureRowsByDevice: [GestureInput.Device: [OnboardingKeyFamily]] = [:]
    /// The device the step shows: Trackpad first where it has rows.
    var gestureDevice: GestureInput.Device = .trackpad

    /// Zero-based index of current step in `plannedSteps`.
    var progressIndex: Int? {
        plannedSteps.firstIndex(of: step)
    }

    /// Whether the tour reached a closing beat (SettingsShellSurfacingTests).
    private(set) var reachedEnd = false

    /// Clears the `reachedEnd` flag between presentations.
    func clearReachedEnd() {
        reachedEnd = false
    }

    /// The tour window closed: nothing it held stays held.
    func endPresentation() {
        wallpaper.drop()
        holdBarsRevealed(false)
    }

    /// Registers/unregisters the login item to match `openAtLogin`.
    /// Wired to `LoginItemManager`; a no-op stub keeps the model
    /// testable without touching `SMAppService`.
    var onSetLoginItem: (Bool) -> Void = { _ in }
    var onOpenSettings: () -> Void = {}
    /// Starts window management — the grant page's Start Tiling.
    var onStartTiling: () -> Void = {}
    /// The closing page's ONE exit (#1365): ends the tour inside
    /// Settings, at the Mac Checklist — the card reaches a new
    /// user only if the tour hands them to it.
    var onFinish: () -> Void = {}
    /// The starter setup's title; read per render, since the seed
    /// lands after a first run's tour is wired (#1662).
    var starterTitle: () -> StarterTitle? = { nil }
    /// The live tuning the schematics draw, so the picture on day
    /// one is the picture Settings shows.
    var tilingSettings: () -> TilingSettings = { TilingSettings() }
    /// The chord families the keys step teaches, read from the
    /// live layer.
    var keyFamilies: () -> [OnboardingKeyFamily] = { [] }

    /// Holds every hiding bar shown (`KiwiCore.holdBarsRevealed`).
    var holdBarsRevealed: (Bool) -> Void = { _ in }
    /// The bars step's own state (#2515).
    let bars = OnboardingBarsModel()
    /// The ⌘⇥ question's own state (#3952).
    let switcher = OnboardingSwitcherModel()
    /// The Spaces step's "Start with" choice (#3294).
    let start = OnboardingStartModel()
    /// The looks step's wallpaper button (#4115).
    let wallpaper = OnboardingWallpaperModel()

    // MARK: - Looks step (#1720)

    /// Bumped by every paint and revert, when the step appears and when
    /// a window becomes key, so the step re-reads the live settings and
    /// the draft.
    private(set) var looksRevision = 0
    /// The settings before this presentation's first paint; nil
    /// until one lands, so a step left untouched writes nothing.
    private(set) var looksBaseline: KiwiCore.TourBaseline?
    /// Whether a paint followed the baseline; the wallpaper button
    /// takes one too.
    private var looksPainted = false
    /// The bundled looks, then every palette a look may name.
    var shelfLooks: () -> [ShelfLook] = { [] }
    var shelfPalettes: () -> [ColorPalette] = { [] }
    /// The live Space labels the look pictures draw.
    var spaceLabels: () -> [SpaceGlyph] = { [] }
    /// Whether Settings holds an unsaved draft, whose Save would
    /// overwrite a paint here.
    var settingsDraftPending: () -> Bool = { false }
    var captureShelfBaseline: () -> KiwiCore.TourBaseline? = {
        nil
    }
    /// Whether a baseline still describes the live profile; one
    /// that does not is re-captured by the next paint.
    var baselineIsLive: (KiwiCore.TourBaseline) -> Bool = { _ in
        true
    }
    /// Paints a look with its palette, or a palette alone, live
    /// and into the live profile (`KiwiCore.paintShelf`).
    var onPaintShelf: (ShelfLook?, ColorPalette?) -> Void = { _, _ in }
    /// Returns whether the restore landed; it is refused once
    /// another profile went live (`KiwiCore.restoreShelf`).
    var onRestoreShelf: (KiwiCore.TourBaseline) -> Bool = { _ in
        false
    }

    /// Sets a drawn look's picture live and into the live profile,
    /// answering whether the screens took it
    /// (`KiwiCore.setTourWallpaper`).
    var onSetWallpaper:
        (ShelfLook, @escaping @MainActor (Bool) -> Void) -> Void = {
            $1(false)
        }
    /// `KiwiCore.revertReturnsWallpaper` and `hasReplacedWallpaper`.
    var revertReturnsWallpaper: (KiwiCore.TourBaseline?) -> Bool = { _ in
        false
    }
    var wallpaperReplaced: (KiwiCore.TourBaseline) -> Bool = { _ in false }

    /// The baseline while it describes the live profile.
    var liveBaseline: KiwiCore.TourBaseline? {
        _ = looksRevision
        return looksBaseline.flatMap { baselineIsLive($0) ? $0 : nil }
    }

    /// A wallpaper set alone has something to undo only where the
    /// baseline's own comes back (#4115).
    var hasLookChanges: Bool {
        liveBaseline.map { looksPainted || wallpaperReplaced($0) } ?? false
    }

    /// Keeps `baseline` unless an earlier one is still live.
    func holdBaseline(_ baseline: @autoclosure () -> KiwiCore.TourBaseline?) {
        guard liveBaseline == nil else { return }
        resetLooks(to: baseline())
    }

    private func resetLooks(to baseline: KiwiCore.TourBaseline? = nil) {
        looksBaseline = baseline
        looksPainted = false
    }

    /// Applies `look` — its shape and its own colours (#1752).
    func pickLook(_ look: ShelfLook) {
        paint(look, nil)
    }

    /// Re-colours the look, keeping the shape — the later pick
    /// wins.
    func pickPalette(_ palette: ColorPalette) {
        paint(nil, palette)
    }

    /// Puts back what the step's first paint replaced.
    func revertLooks() {
        guard let baseline = looksBaseline, !settingsDraftPending()
        else { return }
        wallpaper.drop()
        if onRestoreShelf(baseline) { resetLooks() }
        refreshLooks()
    }

    func refreshLooks() {
        wallpaper.reread()
        looksRevision += 1
    }

    /// A pick that would change nothing writes nothing, so
    /// Revert stays greyed until something changed. The worn look
    /// picked again keeps its wallpaper (#4115).
    private func paint(_ look: ShelfLook?, _ palette: ColorPalette?) {
        guard !settingsDraftPending() else { return }
        let live = tilingSettings()
        var painted = KiwiCore.painted(live, look: look, palette: palette)
        painted.lookWallpaper = live.lookWallpaper
        guard painted != live else { return }
        holdBaseline(captureShelfBaseline())
        looksPainted = true
        if let look { wallpaper.drop(unlessDrawing: look.name) }
        onPaintShelf(look, palette)
        looksRevision += 1
    }

    /// Whether this presentation already left the Spaces step,
    /// whose rows then rest on a return rather than play (#3288).
    private(set) var spacesPlayed = false

    /// The step Back returns to (#3288): the planned step before
    /// this one, never the grant page; nil where Back is not drawn.
    var backStep: Step? {
        guard let index = progressIndex, index > 0 else { return nil }
        let previous = plannedSteps[index - 1]
        return previous == .grant ? nil : previous
    }

    /// Back is navigation, not undo: picks stay, each step's
    /// Revert stays its one undo, and `reachedEnd` stays latched.
    func goBack() {
        guard let backStep else { return }
        step = backStep
    }

    /// The page's Back action, nil where Back is not drawn.
    var back: (() -> Void)? {
        backStep == nil ? nil : { [weak self] in self?.goBack() }
    }

    /// One record for every page: an accessibility press reads the
    /// last click again, which the page before may have refused.
    @ObservationIgnored private var continuedPress = ContinuedPress()

    /// Runs `action` unless `event` is the rest of a press already
    /// made (#3963).
    func goOn(on event: NSEvent?, _ action: () -> Void) {
        guard !continuedPress.refuses(event) else { return }
        action()
    }

    /// Advances to the next step in `plannedSteps`.
    func advance() {
        guard let index = progressIndex else { return }
        // The plan precedes the first shortcuts, so whether there is
        // one to move is asked here (#3952).
        if plannedSteps.dropFirst(index + 1).first == .switcher,
            !switcher.offered()
        {
            plannedSteps.remove(at: index + 1)
        }
        guard index + 1 < plannedSteps.count else { return }
        step = plannedSteps[index + 1]
    }

    /// Commits `openAtLogin` and runs the given exit action (#342).
    func commitLoginItemThen(_ exit: () -> Void) {
        onSetLoginItem(openAtLogin)
        exit()
    }
}
