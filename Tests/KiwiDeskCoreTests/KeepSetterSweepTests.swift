import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Every setting command is run, reported and kept (#4461): one whose
/// value no change report names, or that no keep stores, fails here
/// unless `KeepSetterSamples.unkept` says why.
@Suite("Every setter can be kept (#4461)", .serialized)
@MainActor
struct KeepSetterSweepTests {
    private static let setters = APIReference.dispatchable.filter {
        APIReference.kind(ofName: $0) == .setting
    }

    private static let withProfile = Set(
        KeepSetterSamples.savedWithProfile.map(\.verb)
    )

    /// A screen wide enough to split.
    private func makeCore() throws -> KiwiCore {
        let core = try KeepFixture.core()
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 3000, height: 1000)
            )
        )
        var work = KeepFixture.profile("Work", look: nil)
        work.monitorSets = [MonitorSet(monitors: ["A:3000x1000"])]
        try core.profiles.save(work)
        KeepFixture.load("Work", core)
        return core
    }

    private func touched(
        _ core: KiwiCore,
        _ call: KeepSetterSamples.Call
    ) -> [TouchedLeaf] {
        KeepFixture.report(core, call.verb, call.args).changes?.touched ?? []
    }

    private func keep(_ core: KiwiCore, _ leaves: [TouchedLeaf]) {
        guard !leaves.isEmpty else { return }
        _ = core.execute(
            KiwiCore.keepSettingsCommand,
            args: leaves.map { .string($0.id) }
        )
    }

    @Test("a row names a setting command, and only one place")
    func rowsAreLive() {
        #expect(Self.setters.count > 200)
        let samples = Set(KeepSetterSamples.calls.keys)
        let unkept = Set(KeepSetterSamples.unkept.keys)
        #expect(samples.union(unkept).subtracting(Self.setters).isEmpty)
        #expect(samples.isDisjoint(with: unkept))
        #expect(Self.withProfile.isSubset(of: Self.setters))
        #expect(Self.withProfile.isDisjoint(with: samples.union(unkept)))
        // Each row is run below, or writes a file.
        let run = KeepSetterSamples.unreported.map(\.verb)
        #expect(KeepSetterSamples.writing.union(run) == unkept)
        #expect(KeepSetterSamples.writing.isDisjoint(with: run))
    }

    @Test("each setter's changes are reported, and a keep stores them")
    func settersAreKept() throws {
        let core = try makeCore()
        for verb in Self.setters
        where KeepSetterSamples.unkept[verb] == nil
            && !Self.withProfile.contains(verb)
        {
            for call in KeepSetterSamples.setup[verb] ?? [] {
                keep(core, touched(core, call))
            }
            let leaves =
                KeepSetterSamples.candidates(for: verb, in: core).lazy
                .map { touched(core, .init(verb, $0)) }
                .first { !$0.isEmpty } ?? []
            #expect(!leaves.isEmpty, "\(verb) names no change")
            for leaf in leaves {
                #expect(leaf.notKeepable == nil, "\(verb): \(leaf)")
            }
            keep(core, leaves)
            let judge = core.keepJudge(
                judging: leaves.compactMap { KeepPointer.path($0.id) }
            )
            for leaf in leaves {
                let path = try #require(KeepPointer.path(leaf.id))
                #expect(
                    judge.holds(path),
                    "\(verb): \(leaf.id) is not stored"
                )
            }
        }
    }

    @Test("a pin or a screen number is named, and left to the save")
    func savedWithProfile() throws {
        let core = try makeCore()
        addSecondScreen(core)
        for call in KeepSetterSamples.savedWithProfile {
            let leaves = touched(core, call)
            #expect(!leaves.isEmpty, "\(call.verb) names no change")
            #expect(
                leaves.contains { $0.notKeepable == .savedWithProfile }
                    // Taking back an unsaved pin leaves none to store.
                    || call.verb == "unpin_space",
                "\(call.verb): \(leaves)"
            )
        }
    }

    /// A second screen, right of the first.
    private func addSecondScreen(_ core: KiwiCore) {
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(2),
                name: "B",
                frame: CGRect(x: 3000, y: 0, width: 1000, height: 1000)
            )
        )
    }

    /// The other half of a row: a command listed as kept elsewhere
    /// that starts to report a change belongs in the sweep.
    @Test("a row that a report names is no exemption")
    func unkeptNamesNothing() throws {
        let core = try makeCore()
        for call in KeepSetterSamples.unreported {
            #expect(KeepSetterSamples.unkept[call.verb] != nil)
            let answer = KeepFixture.report(core, call.verb, call.args)
            #expect(answer.isSuccess, "\(call.verb): \(answer)")
            let ids = (answer.changes?.touched ?? []).map(\.id)
            #expect(ids.isEmpty, "\(call.verb): \(ids)")
        }
    }
}
