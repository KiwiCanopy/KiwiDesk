import ApplicationServices

/// How much of the Mac macOS lets this process control. Managing
/// windows takes `full`; every "is it granted" reader means that.
public enum AccessibilityAccess: Equatable, Sendable {
    case none
    /// macOS 27.3's per-app grant: some apps answer, the rest
    /// refuse (#3930).
    case someApps
    case full

    /// Whether window management may run: full access alone.
    public var allowsManaging: Bool { self == .full }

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
                AXIsProcessTrustedWithOptions(
                    [targetOption: everyApp] as CFDictionary
                )
            },
            reachesAnyApp: { AXIsProcessTrusted() }
        )
    }

    /// Public 27.3 constants, looked up at run time because the
    /// build's SDK may predate them; Apple's header asks for the
    /// constant, not its value. The fallbacks are the values read
    /// on 27.3, 2026-12-15.
    static let targetOption = constant(
        "kAXTrustedCheckOptionTargetBundleIdentifier",
        fallback: "AXTrustedCheckOptionTargetBundleIdentifier"
    )
    static let everyApp = constant(
        "kAXTrustedCheckTargetAllApplications",
        fallback: "*"
    )

    static func constant(_ name: String, fallback: String) -> String {
        guard let symbol = dlsym(dlopen(nil, RTLD_LAZY), name) else {
            return fallback
        }
        return symbol.assumingMemoryBound(to: CFString.self)
            .pointee as String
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
