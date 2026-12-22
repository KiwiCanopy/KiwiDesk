import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// With a full-screen Space in front the side still opens on the
/// Space its screen returns to, and VoiceOver calls that Space last
/// shown, never shown (#3486).
@Suite("Desktops side ▸ behind a full-screen Space", .serialized)
@MainActor
struct DesktopsHeldStartTests {
    typealias T = DesktopsStateTests

    private func state(behind: Bool) -> DesktopsState {
        let screen = T.screen(
            [T.line("1", []), T.line("2", [], shown: true)],
            behindFullScreen: behind
        )
        return T.state(DesktopOverview(screens: [screen], yours: nil))
    }

    @Test("it opens on the shown line and says last shown")
    func opensOnTheLastShown() {
        LocalizationManager.shared.select("en")
        let place = DesktopsPlace(screen: 0, line: 1)
        for (behind, words) in [(true, "last shown"), (false, "shown")] {
            let state = state(behind: behind)
            #expect(state.place == place)
            #expect(
                DesktopsText.spoken(state.line(place)!, at: place, in: state)
                    == "Space 2, \(words), Built-in, windows: 0"
            )
        }
    }
}
