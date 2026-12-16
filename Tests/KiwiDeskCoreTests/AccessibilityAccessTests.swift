import Foundation
import Testing

@testable import KiwiDeskCore

/// macOS 27.3's per-app grant makes the plain trust call answer
/// true, so only the every-app answer may read as full (#3930).
/// The four states are the ones measured on 27.3, 2026-12-15.
@Suite("Accessibility access (#3930)")
struct AccessibilityAccessTests {
    private final class Calls {
        var everyApp = 0
        var anyApp = 0
    }

    private func resolve(
        offersPerApp: Bool,
        everyApp: Bool,
        anyApp: Bool,
        _ calls: Calls = Calls()
    ) -> AccessibilityAccess {
        AccessibilityAccess.resolve(
            offersPerApp: offersPerApp,
            reachesEveryApp: {
                calls.everyApp += 1
                return everyApp
            },
            reachesAnyApp: {
                calls.anyApp += 1
                return anyApp
            }
        )
    }

    @Test("a per-app grant is not full access")
    func perAppGrant() {
        #expect(
            resolve(offersPerApp: true, everyApp: false, anyApp: true)
                == .someApps
        )
    }

    @Test("full and missing access read as themselves")
    func fullAndNone() {
        #expect(
            resolve(offersPerApp: true, everyApp: true, anyApp: true)
                == .full
        )
        #expect(
            resolve(offersPerApp: true, everyApp: false, anyApp: false)
                == .none
        )
    }

    /// macOS ignores an option it does not know and answers the
    /// plain question, so a wrong name reads a per-app grant as
    /// full. Where macOS has the constants, they are what is sent.
    @Test("the every-app question uses macOS's own constants")
    func constants() {
        let target = AccessibilityAccess.targetOption
        let everyApp = AccessibilityAccess.everyApp
        #expect(
            target.fallback == "AXTrustedCheckOptionTargetBundleIdentifier"
        )
        #expect(everyApp.fallback == "*")
        let unknown = AccessibilityAccess.PublicConstant(
            "kNoSuchConstant",
            fallback: "f"
        )
        #expect(unknown.exported == nil)
        #expect(unknown.value == "f")
        guard AccessibilityAccess.offersPerApp else { return }
        #expect(target.exported == target.fallback)
        #expect(everyApp.exported == everyApp.fallback)
        let live = AccessibilityAccess.PublicConstant(
            "kAXTrustedCheckTargetAllApplications",
            fallback: "f"
        )
        #expect(live.value == "*")
    }

    /// An older macOS ignores the unknown option today; nothing
    /// may rest on that.
    @Test("an older macOS is asked the plain question alone")
    func olderMacOS() {
        let calls = Calls()
        #expect(
            resolve(
                offersPerApp: false,
                everyApp: false,
                anyApp: true,
                calls
            ) == .full
        )
        #expect(
            resolve(
                offersPerApp: false,
                everyApp: true,
                anyApp: false,
                calls
            ) == .none
        )
        #expect(calls.everyApp == 0)
        #expect(calls.anyApp == 2)
    }
}

/// The poll reports each change of the grant once, with both ends
/// of it, and calls only full access trusted.
@Suite("Permission monitor (#3930)")
@MainActor
struct PermissionMonitorTests {
    private final class Grant {
        var access: AccessibilityAccess = .none
    }

    @Test("each change fires once, with the old and the new access")
    func changes() {
        let grant = Grant()
        let monitor = PermissionMonitor(read: { grant.access })
        var seen: [[AccessibilityAccess]] = []
        monitor.onChange = { seen.append([$0, $1]) }

        monitor.poll()
        #expect(seen.isEmpty)
        for next in [AccessibilityAccess.someApps, .full, .someApps, .none] {
            grant.access = next
            monitor.poll()
            monitor.poll()
        }
        #expect(
            seen == [
                [.none, .someApps],
                [.someApps, .full],
                [.full, .someApps],
                [.someApps, .none],
            ]
        )
    }

    @Test("only full access is trusted")
    func trusted() {
        for (access, want) in [
            (AccessibilityAccess.none, false), (.someApps, false),
            (.full, true),
        ] {
            let monitor = PermissionMonitor(read: { access })
            #expect(monitor.isTrusted == want, "\(access)")
        }
    }
}
