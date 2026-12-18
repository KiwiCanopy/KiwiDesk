import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A per-app grant reads as no permission everywhere (#3930).
@Suite("Accessibility access wiring (#3930)", .serialized, .tags(.census))
@MainActor
struct AccessibilityAccessWiringTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// A second reader of the plain call takes a per-app grant for
    /// full access, the defect itself. The bare prefix covers both
    /// C functions.
    @Test("one file asks macOS whether the process is trusted")
    func oneReader() throws {
        var files: Set<String> = []
        for tree in SourceScan.targetTrees(
            under: Self.root.appendingPathComponent("Sources")
        ) {
            let walker = FileManager.default.enumerator(
                at: tree,
                includingPropertiesForKeys: nil
            )
            while let url = walker?.nextObject() as? URL {
                guard url.pathExtension == "swift",
                    try SourceScan.strippedSource(at: url)
                        .contains("AXIsProcessTrusted")
                else { continue }
                files.insert(url.lastPathComponent)
            }
        }
        #expect(files == ["AccessibilityAccess.swift"])
    }

    /// The live answer is per macOS grant, so no test can call it:
    /// the every-app question carries the target, the other none.
    @Test("the every-app question names every app")
    func liveReads() throws {
        let source = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/Permissions/"
                    + "AccessibilityAccess.swift"
            )
        )
        let body = try #require(
            SourceScan.declarationBody(
                after: "static func current()",
                in: source
            )
        )
        // Whole, so a plain answer joined to the every-app one shows.
        #expect(
            body.filter { !$0.isWhitespace }.contains(
                "resolve(offersPerApp:offersPerApp,reachesEveryApp:{"
                    + "AXIsProcessTrustedWithOptions("
                    + "[targetOption.value:everyApp.value]"
                    + "asCFDictionary)},"
                    + "reachesAnyApp:{AXIsProcessTrusted()})"
            )
        )
        let helper = try SourceScan.functionBody(
            of: "isTrusted",
            in: "AXHelper.swift",
            under: "AX"
        )
        #expect(
            helper.contains(
                "AccessibilityAccess.current().allowsManaging"
            )
        )
    }

    /// Only full access reaches every managed window, so the
    /// gather asks before it lays a grid out.
    @Test("the gather asks for full access before it reads a window")
    func gatherAsksFirst() throws {
        let source = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+Teardown.swift"
            )
        )
        let gather = try #require(
            SourceScan.declarationBody(
                after: "func gatherWindows()",
                in: source
            )
        )
        let ask = try #require(
            gather.range(of: "guard AXHelper.isTrusted() else {")
        )
        let focus = try #require(
            gather.range(of: "trustedFrontmostFocusedWindowID()")
        )
        #expect(ask.lowerBound < focus.lowerBound)
    }

    @Test("leaving full access stops, reaching it starts")
    func transitions() {
        typealias Access = AccessibilityAccess
        let want: [(Access, Access, PermissionTransition)] = [
            (.none, .full, .granted),
            (.someApps, .full, .granted),
            (.full, .none, .lost),
            (.full, .someApps, .lost),
            (.none, .someApps, .stillMissing),
            (.someApps, .none, .stillMissing),
        ]
        for (old, new, transition) in want {
            #expect(
                PermissionTransition.of(from: old, to: new)
                    == transition,
                "\(old) to \(new)"
            )
        }
    }

    /// The surfaces take the polled access itself: a hold alone
    /// cannot tell the page which steps to show.
    @Test("the delegate hands the polled access on")
    func delegateWiring() throws {
        let source = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/AppDelegate+Permissions.swift"
            )
        )
        #expect(
            source.contains(
                "onboardingModel.accessibilityAccess = permissions.access"
            )
        )
        let change = try #require(
            SourceScan.declarationBody(
                after: "func permissionChanged(",
                in: source
            )
        )
        let halves = change.components(separatedBy: "case .stillMissing:")
        try #require(halves.count == 2)
        let lost = halves[0]
        #expect(lost.contains("PermissionTransition.of(from: old, to: new)"))
        for step in [
            "core.stop()", "syncCoreHold()", "notifyPermissionLost(new)",
            "showOnboarding(at: .grant)",
        ] {
            #expect(lost.contains(step), "a lost grant skips \(step)")
        }
        let rest = halves[1].components(separatedBy: "case .granted:")
        try #require(rest.count == 2)
        #expect(rest[0].contains("syncCoreHold()"))
        #expect(!rest[0].contains("core.st"))
        #expect(rest[1].contains("syncCoreHold()"))
        #expect(rest[1].contains("startManaging()"))
        let delegate = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/AppDelegate.swift"
            )
        )
        #expect(
            delegate.contains(
                "self?.permissionChanged(from: old, to: new)"
            )
        )
        #expect(
            delegate.contains(
                "permissions.onChange = { [weak self] old, new in"
            )
        )
        #expect(delegate.contains("self?.resolvePermission()"))
    }

    @Test("the notification says what the grant became")
    func notificationText() throws {
        LocalizationManager.shared.select("en")
        let notify = try SourceScan.functionBody(
            of: "notifyPermissionLost",
            in: "AppDelegate+Notifications.swift",
            under: "KiwiDesk",
            root: "Sources"
        )
        #expect(
            notify.contains("offersPerApp: AccessibilityAccess.offersPerApp")
        )
        let removed = PermissionLostText.body(.none, offersPerApp: true)
        let narrowed = PermissionLostText.body(
            .someApps,
            offersPerApp: true
        )
        #expect(removed.hasPrefix("Its permission was removed."))
        #expect(narrowed.contains("only some apps"))
        // An older macOS keeps its own pane's name.
        #expect(
            PermissionLostText.body(.none, offersPerApp: false)
                .contains("Privacy & Security > Accessibility")
        )
    }
}
