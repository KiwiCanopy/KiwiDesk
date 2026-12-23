import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The motion between the roots (#4152 ▸ Ruling 7): which door plays
/// which arrival, and how the roots overlap. What the shell mounts
/// is `ShellMotionWiringTests`'.
/// Main-actor spend: models and a few hosted stacks.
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

    /// The switch ends on the root the next open shows, so the open
    /// changes no root and still says how it arrives.
    @Test("a fresh open on the root last picked plays nothing")
    func openOnTheSameRootIsStill() {
        let model = model(.advanced)
        model.pickRoot(.simple)
        #expect(model.rootArrival == .drops)
        model.prepareToShow(windowShown: false)
        #expect(model.showsSimple)
        #expect(model.rootArrival == .still)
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
}
