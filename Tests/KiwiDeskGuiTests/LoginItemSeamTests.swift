import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Settings reaches `SMAppService` only through the
/// `AppVerbState.writeLoginItem` / `readAutoStart` seams, which
/// both `makeTestCore` twins pin (#2092, the #565 shape): `mainApp` is the
/// CALLING process, so a live write from a test registers the
/// test helper as a login item.
///
/// Main-actor spend: two models, each awaited on its own seam;
/// the scans run off the main actor.
@Suite("Login item stays behind its seam", .tags(.census))
struct LoginItemSeamTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )
    private static let productionTrees = [
        root.appendingPathComponent("Sources/KiwiDeskCore"),
        root.appendingPathComponent("Sources/KiwiDesk"),
    ]

    /// Where each live touch may be spelled, and how often — the
    /// one copy of who may. `AppVerbState` holds the seams'
    /// defaults; Core's `LoginItemManager` is the one OS caller;
    /// the onboarding wiring feeds `OnboardingModel`'s closure,
    /// whose own default is a no-op.
    private static let allowed: [String: [String: Int]] = [
        "SMAppService" + ".mainApp": ["LoginItemManager.swift": 3],
        // Its declaration and `setEnabled`'s one argument (#2094).
        "service" + "Write": ["LoginItemManager.swift": 2],
        "AutoStartManager" + ".setLoginItem": [
            "AppVerbState.swift": 1
        ],
        "AutoStartManager" + ".current": [
            "AppVerbState.swift": 1
        ],
        "LoginItemManager" + ".setEnabled": [
            "AutoStartManager.swift": 1,
            "AppDelegate+Onboarding.swift": 1,
        ],
    ]

    private static let status = AutoStartStatus(
        level: .off,
        unavailable: nil,
        requiresApproval: false
    )

    @MainActor
    @Test("the setter writes through the injected seam")
    func setterTakesTheSeam() async throws {
        let model = makeTestModel()
        var written: [Bool] = []
        model.core.appVerbs.writeLoginItem = { enabled in
            written.append(enabled)
            return AutoStartStatus(
                level: enabled ? .atLogin : .off,
                unavailable: nil,
                requiresApproval: false
            )
        }
        model.autoStart.status = Self.status
        model.autoStart.loaded = true
        model.setLoginItem(true, reduceMotion: true)
        #expect(model.autoStart.busy)
        #expect(await pollUntil { !model.autoStart.busy })
        #expect(written == [true])
        #expect(model.autoStart.status.level == .atLogin)
    }

    @MainActor
    @Test("the refresh reads through the injected seam")
    func refreshTakesTheSeam() async throws {
        let model = makeTestModel()
        var reads = 0
        model.core.appVerbs.readAutoStart = {
            reads += 1
            return AutoStartStatus(
                level: .atLoginWithAutoRestart,
                unavailable: nil,
                requiresApproval: false
            )
        }
        model.refreshAutoStart()
        #expect(await pollUntil { model.autoStart.loaded })
        #expect(reads == 1)
        #expect(model.autoStart.status.level == .atLoginWithAutoRestart)
    }

    @Test("every live touch is spelled only where allowed")
    func liveTouchesStayHome() throws {
        let testTrees = SourceScan.targetTrees(
            under: Self.root.appendingPathComponent("Tests")
        )
        for (needle, homes) in Self.allowed {
            let sites = try Self.productionTrees.flatMap {
                try SourceScan.identifierSites(of: needle, under: $0)
            }
            var found: [String: Int] = [:]
            for site in sites {
                found[site.file.lastPathComponent, default: 0] += 1
            }
            #expect(found == homes, "\(needle) spelled at \(found)")
            // A pin spelled as the live touch is no pin.
            let inTests = try testTrees.flatMap {
                try SourceScan.identifierSites(of: needle, under: $0)
            }
            #expect(
                inTests.isEmpty,
                "\(needle) in tests: \(inTests.map(\.site))"
            )
        }
    }

    @Test("both makeTestCore twins pin every app-verb seam")
    func factoriesPinTheSeams() throws {
        for tree in ["KiwiDeskCoreTests", "KiwiDeskGuiTests"] {
            let source = try ["TestCore", "TestCoreDesktopPins"].map {
                try SourceScan.strippedSource(
                    at: Self.root.appendingPathComponent(
                        "Tests/\(tree)/\($0).swift"
                    )
                )
            }.joined()
            for pin in [
                "writeLoginItem", "readAutoStart", "logQuery",
                "setLanguage", "fileShiftAnswer", "onTestDesk",
            ] {
                #expect(
                    source.occurrences(of: "core.appVerbs.\(pin) =") == 1,
                    "\(tree) pins \(pin) once"
                )
            }
        }
    }
}
