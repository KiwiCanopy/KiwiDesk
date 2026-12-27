import Foundation
import Testing

/// **Core starts motion in the files that gate it** (#1078).
///
/// `ReduceMotionGateTests` holds `Sources/KiwiDesk` per call, in
/// the argument, because a SwiftUI animation carries one. An
/// AppKit frame write does not — `view.animator().frame = f` has
/// nothing at the call for a scan to read — so Core takes the
/// other shape tests-guards.md sanctions: one home per subsystem,
/// routed through, applied exactly once.
///
/// **Scope is `Sources/KiwiDeskCore`, whole**, and that is the
/// second cut. The first derived the roots from `bars.md`'s
/// `paths:` front matter, which was strictly weaker in both
/// directions: a path line deleted there un-guarded a file
/// silently (guard-prover), and a bar surface landing in a
/// directory that front matter does not name — `bars-motion.md` calls
/// #1229's overview panel the next one — was never scanned at
/// all. Measured 2026-09-06, every needle below occurs in
/// exactly four files Core-wide, so scanning all of it costs one
/// walk and closes both holes; `allowed` carries the files that
/// are not `BarMotion`.
@Suite("Core motion routing (#1078)", .tags(.census))
struct BarMotionSeamTests {
    /// The files the bars' motion lives in: `BarMotion` and its
    /// extensions split at the §2.1 ceiling, one home.
    private static let homes = [
        "BarMotion.swift", "BarMotion+Fade.swift",
        "BarMotion+Reveal.swift", "BarMotion+Mark.swift",
        "BarMotion+Unfold.swift", "BarMotion+Spread.swift",
        "BarMotion+Slide.swift", "BarMotion+Morph.swift",
        "BarMotion+PocketRise.swift", "BarMotion+PocketLight.swift",
        "BarMotion+PocketEntrance.swift",
        "BarMotion+Follow.swift", "BarMotion+HandleFill.swift",
        "BarMotion+PocketFlight.swift",
    ]

    /// Ways to start AppKit or Core Animation motion. Type
    /// spellings, where constructing one IS starting an
    /// animation, plus the property-style
    /// `allowsImplicitAnimation`; `NSAnimation` carries
    /// `NSAnimationContext` too, since `mentions` takes no
    /// trailing boundary.
    ///
    /// `CATransaction` is deliberately absent and
    /// `setAnimationDuration` — its one motion-starting member —
    /// stands in for it. The bare type is how motion is turned
    /// OFF (`begin` / `setDisableActions` / `commit`), so
    /// watching it would need a permanent exemption for the
    /// files that suppress, and a permanent exemption also
    /// passes the next real starter there.
    private static let starters = [
        "NSAnimation", "NSViewAnimation", "CABasicAnimation",
        "CAKeyframeAnimation", "CASpringAnimation",
        "CAAnimationGroup", "CATransition",
        "allowsImplicitAnimation", "setAnimationDuration",
    ]

    /// The call-shaped starter, which needs the walk rather than
    /// a mention: `.animator` with no paren requirement also
    /// answers for a stored `animator` of our own.
    private static let animatorCall = ".animator"

    /// Files that start motion outside `BarMotion`, each naming
    /// its ruling — the one copy of who is exempt.
    ///
    /// The border cues are here because they already stand down
    /// and converting them would remove no defect (§2.4). What
    /// this map does NOT say is that they are guarded: an entry
    /// exempts the whole file, so a SECOND ungated starter added
    /// to one of these three ships green. That is the standing
    /// position `.claude/rules/borders.md` ▸ a cue's animation
    /// names its Reduce Motion read at its site states as an
    /// obligation, because no guard reaches it. What the map
    /// still buys is the FOURTH file: a new Core surface that
    /// animates reds here until someone rules it.
    private static let allowed = [
        "StickyMarkOverlay.swift":
            "gates at its own site; borders.md owns it",
        "StickyMarkPlate.swift":
            "animates only under StickyMarkOverlay's gate",
        "SizeLimitOverlay.swift":
            "gates at its own site; borders.md owns it",
        "CellPlateOverlay.swift":
            "gates at its own site (#3808); borders.md owns it",
    ]

    private static func stripped(_ home: String) throws -> String {
        try SourceScan.strippedSource(
            at: coreRoot.appendingPathComponent("Bar/\(home)")
        )
    }

    private static var coreRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    /// **Residue, stated because it fails OPEN.** Core Animation
    /// starts motion with no spelling at all: a bare write to a
    /// layer property (`layer?.opacity = …`, `strokeEnd = …`)
    /// runs the layer's implicit action over CA's default
    /// duration, and no needle can see it — probed green
    /// (guard-prover). It is not hypothetical, which is why it
    /// is written here: `SpaceBarItemView+DragDrop`'s
    /// `strokeEnd = 1` was exactly that, ungated and racing the
    /// animation added beside it, until a review round moved it
    /// inside the disabled-actions transaction. So a layer write
    /// goes inside one, and this clause is not what tells you
    /// when you forgot. Contrived but legal beside it:
    /// `let proxy = view.animator` detaches the paren
    /// `.animator` requires, and also passes.
    @Test("Core motion starts only where it is gated")
    func motionHasOneHome() throws {
        var strays: [String] = []
        var hits: Set<String> = []
        var scanned = 0
        for file in try SourceScan.censusSources(
            under: Self.coreRoot
        ) {
            scanned += 1
            let name = file.lastPathComponent
            let source = try SourceScan.strippedSource(at: file)
            let text = Array(source)
            var found: [String] = []
            for spelling in Self.starters
            where source.contains(spelling)
                && SourceScan.mentions(spelling, in: text)
            {
                found.append(spelling)
            }
            if !SourceScan.callSites(
                in: text,
                for: Self.animatorCall
            ).isEmpty {
                found.append(Self.animatorCall)
            }
            guard !found.isEmpty else { continue }
            hits.insert(name)
            guard !Self.homes.contains(name), Self.allowed[name] == nil
            else { continue }
            strays.append(
                "\(name): \(found.joined(separator: ", "))"
            )
        }
        // A clause whose expected result is zero matches passes
        // for having scanned nothing. A FLOOR against a tree of
        // hundreds, not the live count, which every added Core
        // file moves (tests-guards.md ▸ a drawn VALUE).
        #expect(scanned >= 200, "scanned \(scanned) files")
        // And the needles must still MATCH: the home file
        // carries them, so a spelling that stops matching reds
        // here instead of emptying the clause above in silence.
        #expect(
            Self.homes.allSatisfy(hits.contains),
            "a home no longer matches any starter: \(Self.homes)"
        )
        #expect(
            strays.isEmpty,
            """
            starts motion outside \(Self.homes) — route it \
            through a gated home, or rule it in `allowed`: \
            \(strays)
            """
        )
        // Every ruling was CONSUMED. A ruling that outlives its
        // site is silent and still silencing, so the next real
        // starter at that file ships green too.
        #expect(
            Self.allowed.keys.allSatisfy(hits.contains),
            "a ruling fires on nothing: \(Self.allowed.keys)"
        )
    }

    /// The home file's members are exactly the censused ones,
    /// each naming its own gate, and no member that starts
    /// motion is censused as starting none.
    ///
    /// Read through `SourceScan.memberBodies`, which walks `var`
    /// and `let` beside `func` and returns overloads separately
    /// — `BarMotion` spells two of its own members as
    /// properties, and a name-keyed `func`-only walk was blind
    /// to both shapes (code review).
    @Test("Every member of BarMotion is censused and gated")
    func everyMemberIsCensused() throws {
        let members = try Self.homes.flatMap {
            SourceScan.memberBodies(in: try Self.stripped($0))
        }
        let names = members.map(\.declaration)
        #expect(
            Set(names) == Set(Self.members.keys),
            """
            BarMotion's members and the census disagree — a \
            member added here owes an entry naming the gate it \
            reaches: \
            \(Set(names).symmetricDifference(Self.members.keys))
            """
        )
        #expect(
            names.count == Set(names).count,
            "an overload shares a census entry: \(names)"
        )
        #expect(
            Set(Self.ungated.keys).isSubset(of: Self.members.keys),
            "an ungated ruling names no member: \(Self.ungated.keys)"
        )
        for (name, body) in members {
            guard let needles = Self.members[name] else {
                continue
            }
            for needle in needles {
                #expect(
                    body.contains(needle),
                    "\(name) does not name \(needle)"
                )
            }
            if needles.contains("isReduced"), let decision = needles.first {
                #expect(
                    Self.handsOnTheRead(body, to: decision),
                    "\(name) hands \(decision) something other than isReduced"
                )
            }
            if Self.ungated[name] != nil {
                #expect(
                    !body.contains("isReduced")
                        && !body.contains("reduceMotion"),
                    "\(name) is ruled ungated but reads the flag"
                )
                // Its own body, or a member it names that does: a
                // needle alone is already required above.
                let moving = members.filter { Self.startsMotion($0.body) }
                    .map { $0.declaration + "(" }
                #expect(
                    Self.startsMotion(body)
                        || needles.contains { moving.contains($0) },
                    "\(name) is ruled ungated but starts no motion"
                )
                continue
            }
            guard needles.isEmpty, Self.startsMotion(body) else {
                continue
            }
            Issue.record(
                "\(name) starts motion, censused as gateless"
            )
        }
    }

    /// Whether the gated decision is handed the live read: naming
    /// `isReduced` beside a constant argument gates nothing
    /// (guard-prover, #1517).
    private static func handsOnTheRead(
        _ body: String,
        to decision: String
    ) -> Bool {
        let squash = { (text: String) in
            text.split(whereSeparator: \.isWhitespace).joined()
        }
        guard
            let args = SourceScan.callArguments(of: decision, in: body)
        else { return false }
        // A whole argument, never a prefix: `isReduced || true`
        // names the read and gates nothing.
        let ends = { (text: String, needle: String, allowed: Set<Character>) in
            guard let hit = text.range(of: needle) else { return false }
            guard let next = text[hit.upperBound...].first else {
                return true
            }
            return allowed.contains(next)
        }
        let handed = squash(args)
        if ends(handed, "reduceMotion:isReduced", [",", ")"]) {
            return true
        }
        // The one ruled narrowing: the expand's own scope, which
        // Reduce Motion keeps (owner ruling, 2026-10-21).
        if ends(handed, "reduceMotion:isReduced&&!inExpand", [",", ")"]) {
            return true
        }
        let letters = Set(
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_"
        )
        return handed == "reduceMotion:reduceMotion"
            && ends(squash(body), "letreduceMotion=isReduced", letters)
    }

    /// Whether a member's body reaches a motion starter.
    private static func startsMotion(_ body: String) -> Bool {
        let text = Array(body)
        if starters.contains(where: {
            body.contains($0) && SourceScan.mentions($0, in: text)
        }) {
            return true
        }
        return !SourceScan.callSites(
            in: text,
            for: animatorCall
        ).isEmpty
    }
}
