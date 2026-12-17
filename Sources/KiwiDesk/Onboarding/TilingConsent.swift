import Foundation
import KiwiDeskCore

/// Whether the user has asked KiwiDesk to start tiling (#2050).
///
/// Three states: an explicit `false` is a first run that has not
/// pressed Start Tiling; an absent key is an install from before
/// the gate, which counts as started once trusted.
enum TilingConsent {
    static let key = "onboarding.tilingStarted"

    /// Whether this launch may start managing windows.
    static func hasStarted(
        isTrusted: Bool,
        _ defaults: UserDefaults = AppDefaults.store
    ) -> Bool {
        guard defaults.object(forKey: key) != nil else {
            return isTrusted
        }
        return defaults.bool(forKey: key)
    }

    /// Settles the state at launch. A granted permission, or the
    /// discovery beat already shown (`OnboardingDiscovery`), marks
    /// an install from before the gate; anything else is a first
    /// run, which waits for Start Tiling and, where the Mac holds no
    /// setup yet, owes the ⌘⇥ question (#3952).
    static func seedAtLaunch(
        isTrusted: Bool,
        hasSetup: Bool,
        _ defaults: UserDefaults = AppDefaults.store
    ) {
        guard defaults.object(forKey: key) == nil else { return }
        let before = isTrusted || OnboardingDiscovery.hasShown(defaults)
        defaults.set(before, forKey: key)
        if !before, !hasSetup { SwitcherQuestion.owe(defaults) }
    }

    /// Records the press; every later launch and re-grant starts
    /// on its own.
    static func markStarted(_ defaults: UserDefaults = AppDefaults.store) {
        defaults.set(true, forKey: key)
    }
}

/// Why window management is not running, if it is not — the one
/// value every surface narrating it reads (#2050).
enum CoreHold: Equatable {
    case running
    /// Accessibility is missing, or reaches only some apps.
    case permissionMissing
    /// Granted, but Start Tiling was never pressed.
    case notStarted

    static func of(isTrusted: Bool, hasStarted: Bool) -> CoreHold {
        guard isTrusted else { return .permissionMissing }
        return hasStarted ? .running : .notStarted
    }
}
