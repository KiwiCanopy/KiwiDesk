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
                    [targetOption.value: everyApp.value]
                        as CFDictionary
                )
            },
            reachesAnyApp: { AXIsProcessTrusted() }
        )
    }

    static let targetOption = PublicConstant(
        "kAXTrustedCheckOptionTargetBundleIdentifier",
        fallback: "AXTrustedCheckOptionTargetBundleIdentifier"
    )
    static let everyApp = PublicConstant(
        "kAXTrustedCheckTargetAllApplications",
        fallback: "*"
    )

    /// A public 27.3 string constant, looked up at run time because
    /// the build's SDK may predate it; Apple's header asks for the
    /// constant, not its value. `fallback` is the value read on
    /// 27.3, 2026-12-15.
    struct PublicConstant {
        let fallback: String
        /// What this macOS holds, nil where it has no such constant.
        let exported: String?

        var value: String { exported ?? fallback }

        init(_ name: String, fallback: String) {
            self.fallback = fallback
            exported = dlsym(dlopen(nil, RTLD_LAZY), name).map {
                $0.assumingMemoryBound(to: CFString.self)
                    .pointee as String
            }
        }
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
