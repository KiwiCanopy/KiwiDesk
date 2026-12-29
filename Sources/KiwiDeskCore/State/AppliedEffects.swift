import CoreGraphics
import Foundation

/// Computed side-effect facts returned by `StateCoordinator.apply`
/// (`KiwiCore+PreFold.swift`, #166, #1049 review).
public struct AppliedEffects: Sendable {
    /// Window removal metadata if event destroyed a tracked window.
    var removedWindow: RemovedWindow?

    /// The departed windows an app's exit ended, each owed its
    /// `window_destroyed` (#4046).
    var closedAtExit: [StateCoordinator.DepartedWindow] = []

    /// Active space focus preceding a focus change (#152, #158), and
    /// the focus a new window's grant took in the active Space (#3024).
    /// Set by those two folds and read only on their own event's arm.
    var focusBefore: WindowID?

    /// Whether a new window took the active Space's focus because its
    /// app holds the keys (#3971).
    var arrivedFocused = false

    /// The trackers ahead of a focus report for a window outside the
    /// active Space, which a raise echo's revert restores (#3826).
    var trackersBefore: FocusTrackers?
    /// The last focus ahead of a focus report (#3826), and ahead of
    /// the focus a new window's grant took (#3850).
    var keyBefore: WindowID?
    /// The close-return candidate ahead of a focus report (#3847).
    var candidateBefore: WindowID?

    /// Whether float state flipped from remembered title override (#160).
    var floatFlipped = false

    /// Whether newly created window was deminiaturized (#40).
    var appearedWasMinimized = false

    /// The arrival returns from its app's hide (#3822).
    var returnedFromHide = false

    /// The row the arrival was minimized from (#4236).
    var minimizedFrom: MinimizedRow?

    struct MinimizedRow: Sendable, Equatable {
        let space: SpaceID
        let desktop: SkyLight.SpaceID?
    }

    /// Whether window returned to a remembered space assignment.
    var hadRememberedSpace = false

    /// Whether the window holds a pocket slot, re-adopted after a
    /// hide or a restart: its `window_created` says `returned`
    /// (#2630).
    var returnedToPocket = false

    /// The snapshot frame a late-restored window is owed (#1362),
    /// consumed from `restoredFrames` by this create.
    var restoredFrame: CGRect?

    /// Destination space if window was rehomed to active screen
    /// (`ArrivalScreenHomeTests`, #1010).
    var rehomedToScreenSpace: SpaceID?

    /// The Space an arrival kept over the screen it landed on, since
    /// a screen change left it there (#4451).
    var keptThroughScreenChange: SpaceID?

    /// The Space the create's app rule chose, when it is not the
    /// active one — the launch follow's one input from the fold
    /// (#1599, `LaunchFollowTests`).
    var placedByAppRule: SpaceID?

    /// The Space the app rule named for a popup the fold filed
    /// where the user is instead, when it is not the active one:
    /// the popup may ride its app's launch follow (#3189).
    var popupSkippedRule: SpaceID?

    /// A titled Space rule's one late match (#3341): the window,
    /// the Space its first matching title names, and when it
    /// arrived. KiwiCore judges the press and the bound, and files.
    var lateTitledRule: LateTitledRule?

    struct LateTitledRule: Sendable, Equatable {
        let window: WindowID
        let space: SpaceID
        let arrivedAt: Date
    }

    /// Whether the create paid a Desktop return's owed focus
    /// (`ReturningFocusFoldTests`, #1207).
    var paidReturningFocus = false

    /// Whether the create placed a window returning from a CLOSE
    /// as a new one — its app rule or the active Space, the focus
    /// a new window gets (#1414/#1561, `ClosedReturnFocusTests`).
    var closedReturnPlacedAsNew = false

    /// A new window the fold placed by `new_window_placement`, and
    /// the focus that placement read (#3601): layout undo replays
    /// the same insert into its stored steps.
    var spawnPlaced: SpawnPlaced?

    struct SpawnPlaced: Sendable, Equatable {
        let window: WindowID
        let space: SpaceID
        let placement: SpawnPlacement
        let anchor: WindowID?
    }

    /// A hide's return, or an un-minimize in its own Space (#4236),
    /// the fold placed back at its departed rank (#1207): layout undo
    /// replays it by that rank (#3882).
    var rankPlaced: RankPlaced?

    struct RankPlaced: Sendable, Equatable {
        let window: WindowID
        let space: SpaceID
        let rank: Int
    }

    /// Snapshot of facts erased when destroying a tracked window (#674).
    struct RemovedWindow: Sendable {
        let app: String?
        let bundleID: String?
        /// For the away ledger's entry (#1875 lists it by title).
        let title: String?
        /// The owner, for the away ledger's entry (#1146) — which
        /// a transient overlay (#300) never gets.
        let pid: pid_t?
        let isTransientOverlay: Bool
        let space: SpaceID?
        let focusLost: Bool
        /// Window index in tiled slot order prior to removal
        /// (#674), in the real active-space frame. Honored on the
        /// `focusLost` path, where the removed window WAS the
        /// active space's focused slot and its home is therefore
        /// that space; a consumer on any other removal is reading
        /// a row it did not ask about, so re-derive (#1225).
        let tiledSlot: Int?
    }
}
