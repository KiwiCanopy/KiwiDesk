import Foundation
import Testing

/// The plate fit's production wirings (#3822): the census of every
/// door that fits, the handler's fit ahead of its retile with its
/// Spaces handed to the undo rebase, and the trade, the settle and
/// the apply left without one. The behavioural halves are
/// `BspPlateFitEventTests`, `BspPlateFitActTests` and
/// `BspPlateFitUndoTests`; this holds what a fixture cannot see —
/// a door added or moved past the retile it must precede.
@Suite("Plate fit wiring needle (#3822)")
struct PlateFitWiringNeedleTests {
    private var core: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    private func flat(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: core.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }

    private func body(
        _ function: String,
        in file: String,
        under dir: String
    ) throws -> String {
        try SourceScan.functionBody(of: function, in: file, under: dir)
            .filter { !$0.isWhitespace }
    }

    /// The calls of `fitPlates(` and `fittingPlates(` per file,
    /// declarations left out. A spelling with whitespace before the
    /// paren is counted too.
    private func fitCalls() throws -> [String: Int] {
        let pattern = try NSRegularExpression(
            pattern: #"(?<![A-Za-z0-9_])(fitPlates|fittingPlates)\s*\("#
        )
        var out: [String: Int] = [:]
        let files = FileManager.default.enumerator(
            at: core,
            includingPropertiesForKeys: nil
        )
        while let url = files?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let text = try SourceScan.strippedSource(at: url)
            let range = NSRange(text.startIndex..., in: text)
            let calls = pattern.matches(in: text, range: range).filter {
                let before = (text as NSString).substring(
                    to: $0.range.location
                )
                return !before.hasSuffix("func ")
            }
            if !calls.isEmpty { out[url.lastPathComponent] = calls.count }
        }
        return out
    }

    /// One door per row; a new one joins with its reason. Two
    /// `fitPlates(in:` calls in the fit's own file serve the event
    /// and act doors.
    @Test("Every door that fits is on the register")
    func doorsAreCensused() throws {
        let calls = try fitCalls()
        #expect(!calls.isEmpty)
        #expect(
            calls == [
                // The event fold: opens, closes, hides, minimizes.
                "KiwiCore+Events.swift": 1,
                // `fileMembership`: a move between Spaces.
                "KiwiCore+SpaceCommands.swift": 1,
                // A Float or a Tile.
                "KiwiCore+FloatCommands.swift": 1,
                // A pocketing mark, out or straight in.
                "KiwiCore+PocketWindow.swift": 1,
                "KiwiCore+PocketNamed.swift": 1,
                "KiwiCore+PlateFit.swift": 2,
                "KiwiCore+PlateFitOpen.swift": 1,
            ]
        )
    }

    @Test("The handler fits only ahead of its retile")
    func handlerFitsBeforeRetile() throws {
        let handle = try body(
            "handle",
            in: "KiwiCore+Events.swift",
            under: "App"
        )
        let leaving = handle.range(
            of: "letleaving=plateFitLeaving(of:event)"
        )
        let fold = handle.range(of: "leteffects=state.apply(event)")
        // Gated on the verdict, so a deferred retile fits nothing.
        let fit = handle.range(of: "ifwillRetile{fitPlates(after:event,")
        let retile = handle.range(
            of: "retile(newlyCreatedWindow:newlyCreatedWindow)"
        )
        #expect(leaving != nil && fold != nil && fit != nil)
        #expect(retile != nil)
        if let leaving, let fold, let fit, let retile {
            #expect(leaving.lowerBound < fold.lowerBound)
            #expect(fold.lowerBound < fit.lowerBound)
            #expect(fit.lowerBound < retile.lowerBound)
        }
    }

    @Test("Every fit reaches the event's rebase through the ledger")
    func fitsReachTheRebase() throws {
        let fit = try flat("App/KiwiCore+PlateFit.swift")
        #expect(fit.contains("plateFit.eventFits.formUnion(fitted)"))
        let rebase = try body(
            "rebaseLayoutUndo",
            in: "KiwiCore+LayoutUndoRebase.swift",
            under: "App"
        )
        // The fold's carry, then the sizing-only event's.
        #expect(
            rebase.contains("carryPlateFits(plateFit.eventFits,into:&history)")
        )
        #expect(
            rebase.contains(
                "carryPlateFits(plateFit.eventFits,"
                    + "into:&layoutHistory.history,"
                    + "where:plateFit.satAtFit.contains)"
            )
        )
        // `carryPlateFits` is the one carrier of a fit into undo.
        var carries: [String] = []
        let files = FileManager.default.enumerator(
            at: core,
            includingPropertiesForKeys: nil
        )
        while let url = files?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let text = try SourceScan.strippedSource(at: url)
            if text.contains(".carrySizing(") {
                carries.append(url.lastPathComponent)
            }
        }
        #expect(carries == ["KiwiCore+LayoutUndoRebase.swift"])
        let fold = try body(
            "layoutUndoFold",
            in: "KiwiCore+LayoutUndoRebase.swift",
            under: "App"
        )
        #expect(fold.contains("plateFit.eventFits=[]"))
        #expect(fold.contains("plateFit.satAtFit=[]"))
    }

    @Test("A move fits around its filing; a restore and a trade do not")
    func membershipWrapsTheFiling() throws {
        let membership = try body(
            "fileMembership",
            in: "KiwiCore+SpaceCommands.swift",
            under: "Commands"
        )
        #expect(
            membership.contains(
                "restoring?[]:Set([target,from].compactMap{$0})"
                    + "fittingPlates(in:reshaped){addFocusedToSpace("
            )
        )
        let settle = try body(
            "settleFiling",
            in: "KiwiCore+SpaceCommands.swift",
            under: "Commands"
        )
        let trade = try body(
            "fileTrade",
            in: "KiwiCore+MoveWindow.swift",
            under: "Commands"
        )
        for scanned in [settle, trade] {
            #expect(!scanned.isEmpty)
            #expect(!scanned.contains("fitPlates("))
            #expect(!scanned.contains("fittingPlates("))
        }
    }

    @Test("A Float fits around its flag write, ahead of its retile")
    func floatFitsBeforeRetile() throws {
        let float = try flat("Commands/KiwiCore+FloatCommands.swift")
        let fit = float.range(
            of: "fittingPlates(in:home.map{[$0]}??[]){"
                + "writeFloatFlag(id,floating,reason:reason)}"
        )
        let retile = float.range(of: "retile(stateChange:")
        #expect(fit != nil && retile != nil)
        if let fit, let retile {
            #expect(fit.lowerBound < retile.lowerBound)
        }
    }

    @Test("Every pass pays an open's late fit before its motion")
    func retilePaysTheOpenFirst() throws {
        let retile = try body(
            "retile",
            in: "KiwiCore+Retile.swift",
            under: "App"
        )
        let pay = retile.range(of: "fitOpenedPlates()")
        let motion = retile.range(of: "armPlateMotion()")
        #expect(pay != nil && motion != nil)
        if let pay, let motion {
            #expect(pay.lowerBound < motion.lowerBound)
        }
    }

    @Test("A subrole or overlay change fits nothing")
    func subroleAndOverlayNeverFit() throws {
        // The whole file: no arm anywhere in the fit names either.
        let fit = try flat("App/KiwiCore+PlateFit.swift")
        #expect(fit.contains("case.windowFullscreenChanged(letid,false)"))
        #expect(fit.contains("case.windowFloatChanged(letid,_)"))
        #expect(!fit.contains("windowSubroleChanged"))
        #expect(!fit.contains("windowOverlayChanged"))
        #expect(fit.contains("default:break"))
    }
}
