import Foundation
import KiwiDeskCore

/// The New Screen Setup window's answers (#3648, #3644): Later, Use,
/// Copy… and New Profile…, each through its Core door with the
/// arrangement the window shows.
extension NewScreenSetupModel {
    /// Later: runs the pick for the session alone (#3644 ▸ previews
    /// ruling 1); what the ask opened with already runs. On a count
    /// the pick does not store, with the window's edits; on one it
    /// stores, its own arrangement renumbered, any edits Copy… holds
    /// set aside (ruling 2026-12-03).
    func later() {
        let edits = holdsEdits && !storesArrangement
        guard picked != ask.suggested || order != openedOrder || edits
        else { return close() }
        let name = picked
        let chosen = edits ? arrangement : nil
        run {
            try core.laterForNewScreens(
                named: name,
                order: order,
                arrangement: chosen
            )
        }
    }

    /// The primary button: Use answers at once; Copy… and New
    /// Profile… ask a name first.
    func primary() {
        switch choice {
        case .use:
            guard let picked else { return }
            let chosen = fixesArrangement ? nil : arrangement
            run {
                try core.useForNewScreens(
                    named: picked,
                    order: order,
                    arrangement: chosen,
                    alwaysUse: alwaysUse && !isBound
                )
            }
        case .copy, .new:
            newName = ""
            naming = true
        }
    }

    /// The name alert's Save. Copy… starts with the arrangement the
    /// window shows (#3644 ▸ previews ruling 4); New Profile… lays
    /// out the Standard, numbered left to right where a profile's
    /// numbers are what the greyed picture shows.
    func confirmName() {
        let name = newName
        newName = ""
        switch choice {
        case .use: return
        case .copy:
            guard let picked else { return }
            let chosen = arrangement
            run {
                try core.copyForNewScreens(
                    of: picked,
                    named: name,
                    order: order,
                    arrangement: chosen,
                    alwaysUse: alwaysUse
                )
            }
        case .new:
            let standard =
                picked == nil ? order : core.newScreenSetupOrder(for: nil)
            run {
                try core.newProfileForNewScreens(
                    named: name,
                    order: standard,
                    alwaysUse: alwaysUse
                )
            }
        }
    }

    /// Closes on success, and on screens that changed since the ask,
    /// whose report owes its own answer; any other refusal stays to
    /// say why.
    private func run(_ act: () throws -> Any) {
        do {
            _ = try act()
            close()
        } catch NewScreenSetupRefusal.screensChanged {
            close()
        } catch {
            core.onLog("new screen setup failed: \(error)")
            switch error as? NewScreenSetupRefusal {
            // The profile changed under the window, so the shown
            // arrangement would be refused again (#3992).
            case .arrangementInvalid, .arrangementStored:
                restoreSuggestion()
            case .noStandard, .screensChanged, nil:
                break
            }
            // A failed claim left the profile in use (#4089).
            if let claim = error as? ProfileClaimFailed {
                closesAfterFailure = true
                failure = ProfileFailure.load(claim, in: core.profiles)
            } else {
                failure = ProfileFailure(
                    title: NewScreenSetupWords.failedTitle,
                    message: NewScreenSetupWords.failed(error)
                )
            }
        }
    }

    /// The failure alert's end, which both its button and its binding
    /// report.
    func dismissFailure() {
        failure = nil
        guard closesAfterFailure else { return }
        closesAfterFailure = false
        close()
    }
}
