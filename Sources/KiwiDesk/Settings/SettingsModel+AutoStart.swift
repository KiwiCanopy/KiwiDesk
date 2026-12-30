import KiwiDeskCore
import SwiftUI

/// Auto-start status and mutations for Settings (#678, #1071).
extension SettingsModel {
    /// Re-reads the live auto-start status from LaunchServices / launchctl.
    func refreshAutoStart() {
        guard !autoStart.busy else { return }
        Task {
            let status = await core.readAutoStart()
            autoStart.status = status
            autoStart.loaded = true
        }
    }

    /// Sets login item enabled state (#1071, #342).
    func setLoginItem(_ enabled: Bool, reduceMotion: Bool) {
        guard autoStart.status.level != .atLoginWithAutoRestart else {
            return
        }
        guard enabled != autoStart.status.level.opensAtLogin else {
            return
        }
        autoStart.busy = true
        Task {
            let result = await core.writeLoginItem(enabled)
            autoStart.status = result
            autoStart.loaded = true
            autoStart.busy = false
            // Core refused an unstable copy: nothing was applied.
            guard result.registerable else { return }  // #2094
            flashAutoStart(
                result.level,
                reduceMotion: reduceMotion
            )
        }
    }

    /// Displays confirmation for `level` and schedules fade (2.5s duration).
    private func flashAutoStart(
        _ level: AutoStartLevel,
        reduceMotion: Bool
    ) {
        autoStartFlashToken += 1
        let token = autoStartFlashToken
        let fade: Animation? = reduceMotion ? nil : .default
        withAnimation(fade) { autoStart.applied = level }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard autoStartFlashToken == token else { return }
            withAnimation(fade) { autoStart.applied = nil }
        }
    }

    /// Gate resolver for General section auto-start rows.
    var generalGates: GeneralGates {
        GeneralGates(
            autoStart: autoStart.status,
            autoInstall: updater.autoInstall.unavailable,
            guiManaged: guiManaged
        )
    }
}
