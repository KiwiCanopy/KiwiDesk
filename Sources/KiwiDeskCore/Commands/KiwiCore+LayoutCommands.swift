import AppKit
import Foundation

/// Layout sub-API dispatch (stack.* / bsp.* / scroll.* / grid.* /
/// monocle.*) plus the bars and the window looks. Each layout's
/// own setters live in a sibling file (`KiwiCore+<Layout>Commands`);
/// this routes to them and retiles on success, or only repaints
/// (`repaints`). A setter read later goes to `quietSettingCommand`
/// instead (#4321).
extension KiwiCore {
    func layoutCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        // Reset the per-dispatch z-order deferral (#153); a
        // reordering command below arms it, and it is flushed
        // strictly after this dispatch's forced retile.
        deferredCommandZOrderRestore = false
        // Same shape for the sizing promise (#593): the ratio
        // writers below raise it where they write, and the one
        // trailing retile consumes it. Reset at ENTRY, because a
        // failing command returns before that retile and would
        // otherwise leave it raised for the next dispatch.
        commandSizing = .mayInstantSize
        // The show/hide action redraws the bars and moves no
        // window: a hiding edge reserves only its sliver (#761).
        if let action = APIReference.barAction(of: command) {
            return shelfRevealCommand(action)
        }
        // So does the pocket's list key, which draws for itself: a
        // forced pass would drop learned bounds and re-lay the Space
        // (#2974, device).
        if command == "pocket.toggle_list" {
            return pocketToggleListCommand()
        }
        let reservation = shelfReservations
        let gaps = tiler.settings.gapsInForce
        let response: CommandResponse
        if command.hasPrefix("stack.") {
            response = stackCommand(command, args)
        } else if command.hasPrefix("bsp.") {
            response = bspCommand(command, args)
        } else if command.hasPrefix("scroll.") {
            response = scrollCommand(command, args)
        } else if command.hasPrefix("grid.") {
            response = gridCommand(command, args)
        } else if command.hasPrefix("monocle.") {
            response = monocleCommand(command, args)
        } else if command.hasPrefix("track.") {
            response = trackCommand(command, args)
        } else if command.hasPrefix("app_bar.") {
            response = barCommand(command, args)
        } else if command.hasPrefix("space_bar.") {
            response = spaceBarCommand(command, args)
        } else if command.hasPrefix("kiwishelf.") {
            response = kiwishelfCommand(command, args)
        } else if command.hasPrefix("border.") {
            response = borderCommand(command, args)
        } else if command.hasPrefix("sticky.") {
            response = stickyCommand(command, args)
        } else if command.hasPrefix("floating.") {
            response = floatingCommand(command, args)
        } else if command.hasPrefix("pocket.") {
            response = pocketStyleCommand(command, args)
        } else if command.hasPrefix("maximize.") {
            response = maximizeSettingsCommand(command, args)
        } else if command.hasPrefix("tiling.") {
            response = tilingSettingsCommand(command, args)
        } else {
            response = settingsCommand(command, args)
        }
        let gapsMoved = tiler.settings.gapsInForce != gaps
        // A border write moving gaps that follow it is the gap edit
        // `setGaps` promises for (#593, #4608).
        if gapsMoved, command.hasPrefix("border.set_") {
            promiseAllWindowsSpringSized()
        }
        if response.isSuccess, Self.repaints(command),
            shelfReservations == reservation, !gapsMoved
        {
            // A write that left the layout bounds alone moves no
            // tiled window: repaint, and re-run the float net, whose
            // strips can still move at a corner
            // (#1524, `BarReserveCoreTests` ▸
            // `unchangedReservationSkipsTheRetile` and
            // ▸ `skippedPassReclampsFloats`).
            repaintWithoutPass()
        } else if response.isSuccess {
            // Forced: these are explicit config applies from
            // Lua/CLI (AGENTS.md §5) — un-forced, the engine's
            // ±2 pt tolerance would swallow a small ratio
            // nudge exactly like the 1 pt gap edit that
            // motivated the guardrail.
            retile(pass: .apply, sizing: commandSizing)
            // Now that the reorder's animations are in flight,
            // arm the deferred z-order restore (#153) — it rides
            // their settle instead of the pre-retile frames.
            if deferredCommandZOrderRestore {
                deferredCommandZOrderRestore = false
                scheduleZOrderRestore()
            }
        }
        return response
    }

    /// Draws a changed look where no window moves: every surface a
    /// pass would have handed it to, the plates first, as in a pass
    /// (#4359).
    func repaintWithoutPass() {
        redressCellPlates()
        repaintBarsAndFloatNet(
            animated: tiler.settings.animations.onRelayout
        ) {
            updateRingsAndMarks()
        }
    }

    /// Namespaces whose setters change a look, or a bar whose strip
    /// the reservation compare judges. A setter in one of them that
    /// moves a window joins `repaints`' false arm
    /// (`CommandTrailerTests` ▸ `repaintedLooks`).
    private static let repaintPrefixes = [
        "app_bar.", "space_bar.", "kiwishelf.", "border.", "sticky.",
        "floating.", "pocket.", "tiling.set_off_hides_",
        "monocle.set_app_bar_", "scroll.set_app_bar_",
    ]

    /// Whether `command` repaints and moves no window by itself
    /// (#4327): it runs a pass only where it moved a shelf strip or a
    /// gap that follows the border (#4608), since a forced one opens
    /// every plated window.
    static func repaints(_ command: String) -> Bool {
        switch command {
        case "set_space_icon": true
        // Writes gaps, not a look.
        case "border.fit_gaps": false
        default: repaintPrefixes.contains(where: command.hasPrefix)
        }
    }

    /// Raised by a layout setter that only re-divides room among
    /// the windows already placed — a ratio or slot-size write —
    /// so this dispatch's trailing retile may slide a shrinking
    /// pane's shared edge instead of snapping it (#593).
    ///
    /// Called from the write itself, in the layout's own command
    /// file, so the global setter and its `_override` twin sit in
    /// one switch statement apiece and a maintainer editing either
    /// arm sees the other. `BatchSizing` argues why promising this
    /// of a slot-reassigning command reintroduces #45.
    func promiseAllWindowsSpringSized() {
        commandSizing = .allSpringSized
    }

    /// Shared parsing for the per-layout
    /// `*.set_new_window_placement` commands. Internal so the
    /// split-out layout command files can reuse it.
    func parsePlacement(
        _ args: [JSONValue]
    ) -> SpawnPlacement? {
        guard let raw = args.first?.stringValue else {
            return nil
        }
        return SpawnPlacement(rawValue: raw)
    }

    var placementError: CommandResponse {
        .expected(SpawnPlacement.self)
    }
}
