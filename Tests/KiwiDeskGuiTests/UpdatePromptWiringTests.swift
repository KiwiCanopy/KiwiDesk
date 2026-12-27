import Foundation
import Testing

/// What the seam HANDS Sparkle (#1011).
///
/// Split from `UpdatePromptFocusTests`, which holds what the
/// driver and its policy declare. The cut follows the production
/// one: that suite reads `UpdatePromptDriver.swift`, this one
/// reads `AppUpdater.swift`, and neither can be satisfied by the
/// other's file.
///
/// **This is the half a `guard-prover` round earned.** Counting
/// the objects proved nothing about which one Sparkle is shown
/// through: rewiring `userDriver:` to a stock
/// `SPUStandardUserDriver` left every count at one, the override
/// still built, still stored, still overriding — and dead, with
/// the prompt back behind every window.
///
/// **What these needles hold is the SPELLING of the wiring, not
/// the identity of the object**, and that limit is stated rather
/// than left to be discovered. The two natural escapes are
/// closed; a `typealias` plus a local shadowing the stored
/// property still passes. Closing that needs a type-level check
/// — an `SPUUpdater` built in a test against a fake driver —
/// which is a design change rather than a needle. Read a red
/// here as "the wiring stopped saying what it said", which a
/// legal rename can also mean.
@Suite("The update seam hands Sparkle our driver (#1011)", .tags(.census))
struct UpdatePromptWiringTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )
    private static let seam = "AppUpdater.swift"

    private static func seamSource() throws -> String {
        try SourceScan.strippedSource(
            at:
                root
                .appendingPathComponent("Sources/KiwiDesk/Updates")
                .appendingPathComponent(seam)
        )
    }

    /// Two needles for one fact. Sparkle's stock driver is
    /// SUBCLASSED here and never constructed, so any
    /// `SPUStandardUserDriver(` under the GUI tree is the
    /// rewire; and the driver named at `userDriver:` is the
    /// property the override lives on.
    ///
    /// The scan roots at `Sources/KiwiDesk` alone, which is
    /// sound rather than narrow: `Package.swift` gives the
    /// Sparkle product to that target only, so a stock-driver
    /// construction in `KiwiDeskCore` could not compile.
    @Test("Sparkle shows its UI through the overriding driver")
    func sparkleUsesTheOverridingDriver() throws {
        let stock = try SourceScan.identifierSites(
            of: "SPUStandardUserDriver(",
            under: Self.root
                .appendingPathComponent("Sources/KiwiDesk")
        )
        #expect(
            stock.isEmpty,
            .init(
                rawValue: "Sparkle's stock user driver is "
                    + "subclassed, never constructed — a "
                    + "construction is the #1011 override going "
                    + "dead: "
                    + stock.map(\.site).joined(separator: ", ")
            )
        )

        let text = try Self.seamSource()
        #expect(
            text.contains("driver = UpdatePromptDriver("),
            "the stored driver must be the overriding one"
        )
        guard
            let arguments = SourceScan.callArguments(
                of: "SPUUpdater(",
                in: text
            )
        else {
            Issue.record("no SPUUpdater construction in \(Self.seam)")
            return
        }
        #expect(
            arguments.contains("userDriver: driver"),
            .init(
                rawValue: "SPUUpdater must be handed the "
                    + "overriding driver, not another one. "
                    + "Arguments: " + arguments
            )
        )
    }

    /// The driver's answers come from our policy, not Sparkle's
    /// defaults — a `nil` delegate restores the minimize button
    /// that #1011's activation cannot undo, and drops the
    /// modal-alert activation with it.
    @Test("the driver answers from the policy")
    func driverAnswersFromThePolicy() throws {
        let text = try Self.seamSource()
        guard
            let built = SourceScan.callArguments(
                of: "UpdatePromptDriver(",
                in: text
            )
        else {
            Issue.record("no UpdatePromptDriver construction")
            return
        }
        #expect(
            built.contains("delegate: policy"),
            .init(
                rawValue: "the driver must answer from that "
                    + "policy — a nil delegate is Sparkle's "
                    + "defaults back. Arguments: " + built
            )
        )
    }

    /// The live updater forwards the policy's pending fact and
    /// hands the nudge through (#1013). Unreachable by behavior:
    /// nothing constructs `SparkleUpdater` in a test, correctly —
    /// it starts the scheduled channel — so these needles pin the
    /// SPELLING of the forwarding, the same limit stated above; a
    /// legal rename reds them.
    @Test("the live updater forwards the pending fact and the nudge")
    func liveUpdaterForwardsThePendingFact() throws {
        let text = try Self.seamSource()
        let live = try #require(
            SourceScan.declarationBody(
                after: "final class SparkleUpdater",
                in: text
            )
        )
        #expect(live.contains("updatePending: Bool { policy.updatePending }"))
        #expect(live.contains("get { policy.onUpdatePendingChanged }"))
        #expect(
            live.contains("set { policy.onUpdatePendingChanged = newValue }")
        )
        // The row's step takes the same road (#4305).
        #expect(
            live.contains("updateStep: UpdateMenuStep? { driver.menuStep }")
        )
        #expect(live.contains("set { driver.onMenuStepChanged = newValue }"))
    }

    /// The own window's three hand-offs from the updater (#1542):
    /// the loaded appcast ("everything since your version"), the
    /// cycle's end and the check Try Again starts. Each default is
    /// a silent no-op, so a dropped line shrinks the window to one
    /// version or leaves Try Again waiting forever.
    @Test("the live updater hands the window its appcast and cycle")
    func liveUpdaterFeedsTheWindow() throws {
        let text = try Self.seamSource()
        let live = try #require(
            SourceScan.declarationBody(
                after: "final class SparkleUpdater",
                in: text
            )
        )
        #expect(
            live.contains(
                "observer.onAppcast = { [driver] in driver.loadedItems = $0 }"
            )
        )
        #expect(live.contains("driver.updateCycleFinished()"))
        // Try Again's check goes past the click's bring-forward:
        // its failed window is still open (#1849 review).
        #expect(
            live.contains(
                "driver.startCheck = { [weak self] in "
                    + "self?.startOwnCheck() }"
            )
        )
        // The open answer reaches Settings through the pinned fold.
        #expect(live.contains("updates.state.after("))
        #expect(live.contains(".answered(open: open),"))
    }

    /// "What's new" (#1542): the updater builds ONE record for
    /// the window's Install and the next launch, and hands the
    /// coordinator the feed Sparkle resolved rather than a copy.
    @Test("the live updater hands What's new its record and feed")
    func liveUpdaterWiresWhatsNew() throws {
        let text = try Self.seamSource()
        let live = try #require(
            SourceScan.declarationBody(
                after: "final class SparkleUpdater",
                in: text
            )
        )
        #expect(live.contains("driver.seenRecord = record"))
        #expect(live.contains("record: record,"))
        #expect(live.contains("feedURL: { [updater] in updater.feedURL }"))
    }

    /// The launch origin is read FIRST in didFinishLaunching — the
    /// open event is current only there (measured 2026-09-24:
    /// nil in willFinishLaunching) — and only a user launch the
    /// permission tour does not own opens the window.
    @Test("the app reads the launch origin where the event is live")
    func appReadsLaunchOrigin() throws {
        let source = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/AppDelegate.swift"
            )
        )
        #expect(!source.contains("applicationWillFinishLaunching"))
        let body = try #require(
            SourceScan.declarationBody(
                after: "func applicationDidFinishLaunching",
                in: source
            )
        )
        let firstStatement = body.drop { $0 == "{" || $0.isWhitespace }
        #expect(
            firstStatement.hasPrefix(
                "let origin = LaunchOrigin.of(\n"
                    + "            NSAppleEventManager.shared()"
                    + ".currentAppleEvent\n"
            )
        )
        // The decision is made before boot starts, so a relaunch's
        // window is up to narrate it (#1667).
        let offer = try #require(
            body.range(of: "offerWhatsNew(origin: origin, trusted: trusted)")
        )
        let manage = try #require(body.range(of: "startManaging()"))
        #expect(offer.lowerBound < manage.lowerBound)
        let whatsNew = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/AppDelegate+WhatsNew.swift"
            )
        )
        #expect(
            whatsNew.contains(
                "let tourOwns = OnboardingDiscovery.shouldResume(\n"
                    + "            isTrusted: trusted"
            )
        )
        #expect(
            whatsNew.contains("origin == .user && trusted && !tourOwns")
        )
        // Each gate on its own call: a relaunch after the window's
        // own Install opens whatever the origin, never over the
        // tour, and owes nothing else.
        #expect(
            whatsNew.contains(
                "launched(\n                    opensWindow: opensWindow"
            )
        )
        #expect(
            whatsNew.contains(
                "relaunched(\n            opensWindow: trusted && !tourOwns"
            )
        )
        #expect(whatsNew.contains("if !narrated {"))
    }
}
