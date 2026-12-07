import CoreGraphics
import Foundation
import KiwiDeskCore

/// Screen layout model extension for `SettingsModel` (#678 turn 13b).
extension SettingsModel {
    /// Resolved placement for every Space by the runtime's one
    /// precedence (#53, `SpacePlacement`). One divergence from the
    /// runtime: a pin to a disconnected screen renders as pinned
    /// (the user's intent), while the runtime places the space on
    /// the fallback screen.
    func resolutions() -> [SpaceID: SpaceResolution] {
        let mainID = PositionalDisplays.liveMainID
        var resolved: [SpaceID: SpaceResolution] = [:]
        for space in config.spaces {
            resolved[space] = reading(
                SpacePlacement.resolve(
                    space: space,
                    pins: resolvedPins,
                    displays: displays,
                    mainID: mainID
                ),
                pin: pin(of: space)
            )
        }
        return resolved
    }

    /// Screens area row expansion model (`ScreensFamilyRows`,
    /// #678 turn 13b). Frames are read LIVE off Core, never
    /// snapshotted onto the model: `SettingsWindowController`
    /// republishes on a screen change, and a cached arrangement
    /// is what would go stale behind it.
    var screenRows: ScreensFamilyRows {
        ScreensFamilyRows(
            spaces: config.spaces,
            resolutions: resolutions(),
            pins: resolvedPins,
            displays: displays,
            splits: draftSplits,
            waiting: waitingPins
        )
    }

    /// Converts `SpacePlacement.Resolution` into the view
    /// `SpaceResolution`. A pin to a connected screen keeps its area
    /// key while the draft's split holds that area, else its screen's
    /// area 0, as the runtime's one resolver falls back (#3517 ruling
    /// 22); every other placement lands in area 0.
    private func reading(
        _ resolved: SpacePlacement.Resolution?,
        pin: String?
    ) -> SpaceResolution {
        switch resolved {
        case .pinned(let display):
            // The pin's own key, its area gone → area 0 (ruling 22).
            return .pinned(resolvedPin(pin ?? display.fingerprint))
        case .pinnedAbsent(intent: let pin, fallback: _):
            return .pinned(pin)
        case .main, nil:
            return .main
        }
    }

    /// Returns active space displayed on given screen.
    func showingSpace(on display: DisplayID) -> SpaceID? {
        core.state.workspaces.activeSpace(on: display)
    }

    /// The Space the area `key` names shows on `display` (#3517),
    /// its screen's where the key names no live area.
    func showingSpace(inArea key: String, on display: DisplayID) -> SpaceID? {
        let workspaces = core.state.workspaces
        guard
            let area = workspaces.placement(
                keyed: ScreenAreaKey(parsing: key),
                on: display
            )
        else { return workspaces.activeSpace(on: display) }
        return workspaces.activeSpace(on: area)
    }

    /// Resolves human-readable screen name from fingerprint.
    func screenName(_ fingerprint: String) -> String {
        displays.first {
            $0.fingerprint == fingerprint
        }?.name ?? fingerprint
    }

    /// The one connected screen `matches` picks out, in copy's
    /// words (a twin by its position, #3502); nil where none or
    /// more than one does, which a caller words its own way. A
    /// stored name stays macOS's; only the words move.
    func screenWords(where matches: (Display) -> Bool) -> String? {
        let found = displays.filter(matches)
        return found.count == 1 ? found.first.map(screenLabel) : nil
    }

    /// A screen by the name macOS gives it, in copy's words where
    /// exactly one connected screen carries the name.
    func screenWords(named name: String) -> String {
        screenWords { $0.name == name } ?? name
    }

    /// Active main screen (`PositionalDisplays.liveMainID`).
    /// ONE derivation, because the picture reads it twice — the
    /// Follows main strip and the "main" badge; a second derivation by
    /// fingerprint produced two answers on a twin-screen desk.
    var mainDisplay: Display? { Self.mainDisplay(among: displays) }

    /// The main screen among `displays`, the one derivation the
    /// Screens picture and the New Screen Setup window share (#3648).
    static func mainDisplay(among displays: [Display]) -> Display? {
        let mainID = PositionalDisplays.liveMainID
        return displays.first { $0.id == mainID }
            ?? PositionalDisplays.ordered(
                displays,
                mainID: mainID
            ).first
    }
}

/// Space screen resolution state (#36, #53).
enum SpaceResolution: Equatable {
    case pinned(String)
    /// No pin: follows the main screen (#3805).
    case main
}
