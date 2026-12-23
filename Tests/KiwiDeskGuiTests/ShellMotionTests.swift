import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The shell's transitions (#2737 ruling 13): only the root switch
/// moves, and only a switch landing on Simple owes its sections'
/// converge.
/// Main-actor spend: models and a scan of the Settings tree.
@MainActor
@Suite("Shell motion")
struct ShellMotionTests {
    private func model(_ root: SettingsRoot = .simple) -> SettingsModel {
        let defaults = makeScratchDefaults().defaults
        SettingsRootPreference.write(root, to: defaults)
        return makeTestModel(defaults: defaults)
    }

    @Test("a switch to Simple owes its sections one converge")
    func switchConverges() {
        let model = model(.advanced)
        #expect(!model.nav.convergePending)
        // Simple's sections fly in (#2777), and pay it on arrival.
        model.pickRoot(.simple)
        #expect(model.nav.convergePending)
        model.nav.convergePending = false
        // Advanced's page fades in; it owes nothing (#4152).
        model.pickRoot(.advanced)
        #expect(!model.nav.convergePending)
        model.pickRoot(.simple)
        model.nav.convergePending = false
        // The bare header link is a switch too.
        model.openAdvanced()
        #expect(!model.showsSimple)
        #expect(!model.nav.convergePending)
    }

    /// Inside Advanced a page swaps at once, so no page write owes
    /// a converge; a navigation from Simple shows its page.
    @Test("a sidebar row and a landing owe no converge")
    func pagesSwapAtOnce() {
        let model = model(.advanced)
        model.navigate(to: .bars)
        model.navigate(to: .looks)
        #expect(model.destination == .looks)
        #expect(!model.nav.convergePending)
        // A link from Simple lands on its page, not a converge.
        let simple = self.model()
        simple.navigate(to: .looks)
        #expect(simple.showsSimple == false)
        #expect(simple.destination == .looks)
        #expect(!simple.nav.convergePending)
        // Simple keeps the page Advanced shows next.
        simple.pickRoot(.simple)
        #expect(simple.destination == .looks)
    }

    private func source(_ path: String) throws -> String {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        return try SourceScan.strippedSource(at: file)
            .filter { !$0.isWhitespace }
    }

    /// The branches carry their transitions, and the one spring
    /// they ride is gated in its argument and keyed on the root.
    @Test("the shell mounts each branch's transition, gated")
    func shellMountsTheMotion() throws {
        let shell = try source("SettingsView.swift")
        for needle in [
            "SimpleScreen(model:model)}.transition(simpleTransition)",
            "detailPane}.padding(.leading,span).transition(pageTransition)",
            "SettingsSidebar(model:model,rail:rail)",
            ".transition(sidebarTransition)",
            ".animation(reduceMotion?nil:ShellMotion.spring,"
                + "value:shellBranch)",
            // A page to a page is not a branch change, so it swaps
            // unanimated.
            "model.showsSimple?.simple:.advanced",
        ] {
            #expect(shell.contains(needle), "\(needle)")
        }
        // Simple's sections take the flight and pay its debt
        // (#2777).
        let simple = try source("SimpleScreen.swift")
        #expect(simple.contains(".modifier(converge(0,geo.size))"))
        #expect(
            simple.contains("State(initialValue:!model.nav.convergePending)")
        )
        #expect(
            simple.contains(
                ".onAppear{arrived=truemodel.nav.convergePending=false}"
            )
        )
    }
}
