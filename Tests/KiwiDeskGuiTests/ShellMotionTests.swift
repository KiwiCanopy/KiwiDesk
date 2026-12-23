import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The motion between the roots (#4152 ▸ Ruling 7): which door plays
/// which arrival, and that the shell mounts it on the root alone.
/// Main-actor spend: models, a few hosted stacks and source scans.
@MainActor
@Suite("Shell motion")
struct ShellMotionTests {
    private func model(_ root: SettingsRoot = .simple) -> SettingsModel {
        let defaults = makeScratchDefaults().defaults
        SettingsRootPreference.write(root, to: defaults)
        return makeTestModel(defaults: defaults)
    }

    @Test("the switch and the bare Advanced link drop the root in")
    func switchDrops() {
        let model = model(.advanced)
        #expect(model.rootArrival == .still)
        model.pickRoot(.simple)
        #expect(model.rootArrival == .drops)
        model.show(.simple, arrival: .still)
        model.openAdvanced()
        #expect(!model.showsSimple)
        #expect(model.rootArrival == .drops)
    }

    /// A link to a setting fades its page in whole, so nothing moves
    /// beside the highlight it lands on.
    @Test("a landing from Simple fades its page in")
    func landingFades() {
        let model = model()
        model.navigate(to: .looks)
        #expect(!model.showsSimple)
        #expect(model.destination == .looks)
        #expect(model.rootArrival == .fades)
        let link = self.model()
        link.openAdvanced(SettingsAnchor(destination: .bars))
        link.navigate(to: .bars)
        #expect(link.rootArrival == .fades)
        // Simple keeps the page Advanced shows next.
        model.pickRoot(.simple)
        #expect(model.destination == .looks)
    }

    /// Inside Advanced nothing arrives, and picking the root on
    /// screen restates no arrival.
    @Test("a page to a page arrives nowhere")
    func pagesSwapAtOnce() {
        let model = model(.advanced)
        model.navigate(to: .bars)
        model.browse(to: .looks)
        #expect(model.destination == .looks)
        #expect(model.rootArrival == .still)
        model.pickRoot(.advanced)
        #expect(model.rootArrival == .still)
    }

    /// A link leaves the window on Advanced; the next open returns to
    /// the stored Simple, at rest.
    @Test("a fresh open plays nothing")
    func openIsStill() {
        let model = model()
        model.navigate(to: .looks)
        #expect(model.rootArrival == .fades)
        model.prepareToShow(windowShown: false)
        #expect(model.showsSimple)
        #expect(model.rootArrival == .still)
    }

    /// The edit target's change resets the surfaces while the switch
    /// that caused it plays; the arrival is not one of them.
    @Test("leaving a stored profile for Simple still drops the root in")
    func aResetLeavesTheArrival() {
        let model = model(.advanced)
        model.pickRoot(.simple)
        model.nav.resetSurfaces()
        #expect(model.rootArrival == .drops)
    }

    /// The landing applies once the window draws, so the root it
    /// shows is settled before (`SettingsView.apply`).
    @Test("a fresh open on a landing plays nothing")
    func landingOpenIsStill() {
        let model = model()
        model.land(on: SettingsAnchor(destination: .looks))
        model.prepareToShow(windowShown: false)
        #expect(!model.showsSimple)
        model.navigate(to: .looks)
        #expect(model.rootArrival == .still)
    }

    /// The new root starts while the old one still draws, and the
    /// stagger never runs past the sixth item.
    @Test("no frame between the roots is blank")
    func rootsOverlap() {
        for (root, other) in [
            (ShellMotion.Branch.simple, ShellMotion.Branch.advanced),
            (.advanced, .simple),
        ] {
            #expect(root.wait > 0)
            #expect(root.wait < other.leave)
        }
        let delays = (0...8).map(ShellMotion.stepDelay)
        #expect(delays[0] == 0)
        #expect(delays[1] > 0)
        #expect(delays[5] > delays[4])
        #expect(delays[6] == delays[5])
        #expect(delays[8] == delays[5])
    }

    /// Hands out nothing where its switch is off, as a card that
    /// draws only sometimes does.
    private struct Sometimes: View {
        let on: Bool
        var body: some View {
            if on { Color.red.frame(width: 40, height: 10) }
        }
    }

    /// The column numbers its items and changes nothing else: an
    /// item that draws nothing takes no step and no gap.
    @Test("the column lays out as a plain stack")
    func columnIsAPlainStack() {
        @ViewBuilder func items() -> some View {
            Sometimes(on: false)
            Color.red.frame(width: 100, height: 30)
            Sometimes(on: true)
            ForEach(0..<3) { _ in Color.red.frame(width: 60, height: 20) }
        }
        func size(_ view: some View) -> CGSize {
            NSHostingController(rootView: view)
                .sizeThatFits(in: CGSize(width: 300, height: 900))
        }
        let column = size(ArrivalColumn(spacing: 20) { items() })
        let stack = size(VStack(alignment: .leading, spacing: 20) { items() })
        #expect(column == stack)
        #expect(column.height == 180)
    }

    /// At rest the two title blocks are one height, so the page's top
    /// holds across a switch.
    @Test("both roots' title blocks stand equally tall")
    func titleBlocksShareAHeight() {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(core: makeTestCore())
        model.show(.advanced, arrival: .still)
        model.navigate(to: .spaces)
        model.activeProfile = "Desk"
        let width = SettingsTheme.contentMaxWidth
        let heights = [ShellMotion.Branch.simple, .advanced].map { root in
            NSHostingController(
                rootView: SettingsHeaderBar(model: model, root: root)
            )
            .sizeThatFits(in: CGSize(width: width, height: 400)).height
        }
        #expect(heights[0] == heights[1])
        #expect(heights[1] == SettingsHeaderBar.minHeight)
    }

    private func source(_ path: String) throws -> String {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        return try SourceScan.strippedSource(at: file)
            .filter { !$0.isWhitespace }
    }

    /// Each root leaves in both zones with one transition, and the
    /// zones refuse the animation the switch's press brings, or the
    /// header's height would travel on a click and not on a link.
    @Test("the shell mounts the roots' motion on the root alone")
    func shellMountsTheMotion() throws {
        let shell = try source("SettingsView.swift")
        for root in ["simple", "advanced"] {
            #expect(
                shell.occurrences(
                    of: ".shellRoot(.\(root))"
                ) == 2,
                "\(root)"
            )
        }
        for needle in [
            ".transition(ShellSidebarTransition(span:span))",
            ".environment(\\.rootArrival,model.rootArrival)",
            "model.showsSimple?.simple:.advanced",
            "SettingsHeaderBar(model:model,root:.simple).arrivalStep(0)",
            "SettingsHeaderBar(model:model,root:.advanced).arrivalStep(0)",
        ] {
            #expect(shell.contains(needle), "\(needle)")
        }
        #expect(shell.occurrences(of: "banners.arrivalStep(0)") == 2)
        #expect(!shell.contains(".animation("))
        let chrome = try source("SettingsView+Chrome.swift")
        #expect(chrome.contains(".animation(nil,value:shellBranch)"))
        // Under the switch, whose highlight glides on its press.
        #expect(
            try source("SettingsShellHeader.swift").contains(
                ".frame(height:1)}.animation(nil,value:branch)"
                    + ".overlay(alignment:.topTrailing){rootSwitch}"
            )
        )
        // The pill moves with the sidebar, inside the zone's refusal.
        #expect(
            chrome.contains(
                ".padding(.leading,inset).animation("
                    + "reduceMotion?nil:pillShift,value:shellBranch)"
            )
        )
        // Simple's items are the column's, and Shortcuts' lazy page
        // is one block.
        #expect(
            try source("SimpleScreen.swift")
                .contains("ArrivalColumn(spacing:20){SimpleKiwiHubKeys(")
        )
        #expect(
            try source("Sections/ShortcutsSection.swift")
                .contains("page(expander)}.arrivalStep(0)")
        )
    }

    /// The steps read the arriving root's one update, and both
    /// motions of a step carry the root's wait.
    @Test("the root's phase reaches its steps")
    func phaseReachesTheSteps() throws {
        let layer = try source("ShellRootLayer.swift")
        #expect(
            layer.contains(
                ".environment(\\.rootDropping,arriving&&arrival==.drops)"
                    + ".environment(\\.rootWait,root.wait)"
            )
        )
        #expect(layer.contains("{$0.opacity(arriving&&arrival==.fades?0:1)}"))
        // A step needs a container between it and the transition.
        #expect(
            layer.contains(
                "VStack(spacing:0){self}"
                    + ".transition(ShellRootTransition(root:root))"
            )
        )
        #expect(layer.occurrences(of: ".allowsHitTesting(!gone)") == 2)
        #expect(layer.occurrences(of: ".accessibilityHidden(gone)") == 2)
        // A bare `.offset` jumps inside a scoped animation.
        #expect(layer.contains("{$0.rootLift(gone).opacity(gone?0:1)}"))
        let column = try source("SettingsPageColumn.swift")
        #expect(
            column.contains(
                "letdelay=wait+ShellMotion.stepDelay(index)"
            )
        )
        #expect(column.contains(".delay(delay)){$0.rootLift(dropping)}"))
        #expect(column.contains(".delay(delay)){$0.opacity(dropping?0:1)}"))
        #expect(column.contains("child.arrivalStep(index)"))
    }
}
