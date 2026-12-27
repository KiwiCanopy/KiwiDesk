import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Loans of a Track column whose holder moves or is pocketed too.
extension PocketReturnTests {
    @Test("a restart keeps a loan whose holder is in the pocket")
    func restartKeepsAPocketedHoldersLoan() {
        let core = sharedColumn()
        pocket(core, first)
        pocket(core, second)
        #expect(core.state.pocketForRestart()[0].place?.handedTo == second)
    }

    /// Window 3 is hidden, and window 2 behind it holds its column.
    func hiddenHead() -> KiwiCore {
        let core = makeCore(.track, count: 3)
        core.state.workspaces.withSpace(one) {
            $0.windows = [self.first, self.third, self.second]
            $0.trackBreaks = [self.first, self.third]
            $0.trackWeights = [self.third: 1.5]
        }
        core.handle(.windowHidden(third))
        return core
    }

    @Test("a move of the holder gives the head its width back")
    func movedHolderReturnsTheWidth() {
        let core = hiddenHead()
        #expect(core.state.workspaces[one]?.handedBreaks == [second])
        core.fileMembership(second, into: two, from: one)
        #expect(core.state.departedSlots[third]?.share?.trackWeight == 1.5)
    }

    /// The filing a drop on another display takes.
    @Test("so does a drag")
    func draggedHolderReturnsTheWidth() {
        let core = hiddenHead()
        core.addFocusedToSpace(second, to: two)
        #expect(core.state.departedSlots[third]?.share?.trackWeight == 1.5)
    }

    @Test("so does a trade")
    func tradedHolderReturnsTheWidth() {
        let core = hiddenHead()
        core.state.workspaces.activate(two)
        open(core, 4)
        core.fileTrade(second, WindowID(4))
        #expect(core.state.departedSlots[third]?.share?.trackWeight == 1.5)
        #expect(core.state.workspaces[one]?.trackWeights == [:])
    }

    @Test("undo has no step across a return elsewhere")
    func givingUpClearsTheHistory() {
        let core = sharedColumn()
        pocket(core, first)
        #expect(core.takePocketOut(first))
        #expect(row(core) == [second, third, first])
        core.state.workspaces.activate(two)
        #expect(
            core.execute(
                "toggle_pocket_window",
                args: [.string("1")]
            ).isSuccess
        )
        #expect(row(core, two) == [first])
        _ = core.execute("undo_layout")
        #expect(row(core, two) == [first])
    }

    /// Out at the row's end, window 2 holds window 4's column beside
    /// the claim on window 1's in its slot.
    @Test("a second loan in the row is settled on its own")
    func liveLoanFirst() {
        let core = sharedColumn()
        pocket(core, first)
        pocket(core, second)
        #expect(core.takePocketOut(second))
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [self.third, self.second]
            $0.handedBreaks = [self.second]
        }
        core.state.handColumnOver(to: second, share: nil)
        #expect(core.state.workspaces[one]?.handedBreaks == [])
        #expect(
            core.state.pocketSlot(of: second)?.place?.trackBreak == .handed
        )
    }

    @Test("a hand float goes back to its place, as a Tile leaves it")
    func handFloatReturns() {
        let core = makeCore(.bsp, count: 3)
        #expect(core.setFloating(first, true).isSuccess)
        pocket(core, first)
        core.unmarkPocketWindow(first)
        #expect(row(core) == [first, second, third])
    }

    /// Window 2 holds window 1's column in its slot; out, it is then
    /// lent window 3's, which goes into the pocket.
    @Test("another head's pocketing gives the holder nothing")
    func otherHeadPromotesNobody() {
        let core = sharedColumn()
        pocket(core, first)
        pocket(core, second)
        #expect(core.takePocketOut(second))
        pocket(core, third)
        #expect(
            core.state.pocketSlot(of: second)?.place?.trackBreak == .handed
        )
        core.unmarkPocketWindow(third)
        core.unmarkPocketWindow(second)
        core.unmarkPocketWindow(first)
        let space = core.state.workspaces[one]
        #expect(space?.windows == [first, second, third])
        #expect(space?.trackBreaks == [first, third])
    }

    @Test("a window only marked counts as the head it left as")
    func markedOnlyCountsItsColumn() {
        let core = makeCore(.track, count: 3)
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [self.first, self.third]
            $0.trackWeights = [self.first: 1.5]
        }
        core.markAsPocketWindow(third, retiling: false)
        core.handle(.windowHidden(third))
        core.handle(.windowDestroyed(second, wasMinimized: false))
        #expect(core.state.workspaces[one]?.trackWeights == [first: 1.5])
    }

    @Test("a put-back holder gives the head its width back")
    func putBackHolderReturnsTheWidth() {
        let core = hiddenHead()
        core.state.markPocketWindow(second)
        core.state.pocket[0].place = RowPlace(
            space: one,
            arrangement: core.sizingOwner(of: one),
            desktop: nil,
            rank: 2
        )
        core.state.pocketWindow(second)
        #expect(core.state.departedSlots[third]?.share?.trackWeight == 1.5)
        #expect(core.state.departedSlots[third]?.handedTo == nil)
    }

    @Test("a holder that moves to another column does too")
    func movedColumnReturnsTheWidth() {
        let core = hiddenHead()
        core.state.workspaces.focus(second, in: one)
        #expect(
            core.execute(
                "move_to_track",
                args: [.string("prev")]
            ).isSuccess
        )
        #expect(core.state.departedSlots[third]?.share?.trackWeight == 1.5)
    }
}
