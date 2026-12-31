import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// `withoutSpaceTransition` (#4528): a panel over the screens shows
/// the switch itself, so neither the slide nor the cue plays under it.
extension SpaceSlideSwitchTests {
    @Test(
        "a covered switch plays no slide, and the next one plays again",
        .enabled(if: NSScreen.main != nil)
    )
    func coveredSwitchIsInstant() throws {
        let (core, _) = try makeCore(slide: true)
        core.withoutSpaceTransition {
            core.execute("focus_space", args: [.string("2")])
        }
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
        #expect(!core.spaceSlide.isPlaying)
        core.execute("focus_space", args: [.string("1")])
        defer { core.spaceSlide.end() }
        #expect(core.spaceSlide.isPlaying)
    }

    @Test("a cover inside a cover ends with the outer one")
    func coversNest() {
        let core = makeTestCore()
        core.withoutSpaceTransition {
            core.withoutSpaceTransition {}
            #expect(core.spaceSlide.isCovered)
        }
        #expect(!core.spaceSlide.isCovered)
    }
}

extension FullscreenStandDownTests {
    @Test(
        "a covered switch names no Space",
        .enabled(if: NSScreen.main != nil)
    )
    func coveredSwitchPaysNoCue() throws {
        let (core, box, _) = try #require(makeSpaceCueCore())
        core.withoutSpaceTransition {
            _ = core.execute("focus_space", args: [.string("2")])
        }
        #expect(box.cues.isEmpty)
        _ = core.execute("focus_space", args: [.string("1")])
        #expect(box.cues.map(\.space) == ["1"])
    }
}
