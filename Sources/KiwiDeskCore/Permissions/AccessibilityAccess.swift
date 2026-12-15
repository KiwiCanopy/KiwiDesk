import ApplicationServices

/// How much of the Mac macOS lets this process control. Managing
/// windows takes `full`; every "is it granted" reader means that.
public enum AccessibilityAccess: Equatable, Sendable {
    case none
    /// macOS 27.3's per-app grant: some apps answer, the rest
    /// refuse (#3930).
    case someApps
    case full

    /// Whether this macOS can grant access to some apps only. The
    /// one predicate for the detection and the words about it.
    public static var offersPerApp: Bool {
        if #available(macOS 27.3, *) { return true }
        return false
    }

    /// Asks macOS's permission service, never another app, and
    /// shows no prompt.
    public static func current() -> AccessibilityAccess {
        resolve(
            offersPerApp: offersPerApp,
            reachesEveryApp: {
                // The literal values of the 27.3 constants
                // `kAXTrustedCheckOptionTargetBundleIdentifier` and
                // `kAXTrustedCheckTargetAllApplications`. A macOS
                // that drops the key ignores it and answers as the
                // plain call does (measured 27.3, 2026-12-15).
                let key = "AXTrustedCheckOptionTargetBundleIdentifier"
                return AXIsProcessTrustedWithOptions(
                    [key: "*"] as CFDictionary
                )
            },
            reachesAnyApp: { AXIsProcessTrusted() }
        )
    }

    /// `AXIsProcessTrusted()` answers true for a per-app grant, so
    /// where one can exist only the every-app answer means `full`.
    static func resolve(
        offersPerApp: Bool,
        reachesEveryApp: () -> Bool,
        reachesAnyApp: () -> Bool
    ) -> AccessibilityAccess {
        guard offersPerApp else {
            return reachesAnyApp() ? .full : .none
        }
        if reachesEveryApp() { return .full }
        return reachesAnyApp() ? .someApps : .none
    }
}
