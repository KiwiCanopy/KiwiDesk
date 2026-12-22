import Foundation
import Testing

@testable import KiwiDeskCore

// A closed window comes back as a new one (#1561), so the Space it
// remembered is no longer owed: every reader of "a window will
// come back here" takes `returningSpaces` (#4017, V1-8).

@Suite("A closed window holds no Space number (#4017)")
@MainActor
struct ReturningSpacesTests {
    private let window = WindowID(900_401)

    @Test("a closed window's Space number is minted again")
    func closedWindowFreesItsNumber() {
        let core = makeTestCore()
        let free = core.mintedSpaceNumber()
        core.state.rememberedSpaces[window] = .departed(free)
        core.state.closedDepartures.insert(window)
        #expect(core.mintedSpaceNumber() == free)
    }

    @Test("a window still coming back keeps its number taken")
    func returningWindowKeepsItsNumber() {
        let core = makeTestCore()
        let free = core.mintedSpaceNumber()
        core.state.rememberedSpaces[window] = .departed(free)
        #expect(core.mintedSpaceNumber() != free)
        #expect(core.returningSpaces == [free])
    }
}
