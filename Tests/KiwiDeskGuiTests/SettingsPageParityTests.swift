import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// `open_settings`' pages and the window's destinations are two
/// hand-kept lists (#4365, parity-tests.md).
@Suite("Settings page ↔ destination")
@MainActor
struct SettingsPageParityTests {
    @Test("the map is one to one")
    func bijection() {
        for destination in SettingsDestination.allCases {
            #expect(
                SettingsDestination(page: destination.page) == destination
            )
        }
        for page in SettingsPage.allCases {
            #expect(SettingsDestination(page: page).page == page)
        }
    }

    /// Every page is offered while the live profile is edited, and a
    /// stored one hides some: the refusal has both sides to tell.
    @Test("a stored profile's edit hides some pages, the live one none")
    func reach() {
        let pages = SettingsPage.allCases.map(SettingsDestination.init(page:))
        #expect(
            pages.allSatisfy {
                $0.isReachable(editingStoredProfile: false)
            }
        )
        let hidden = pages.filter {
            !$0.isReachable(editingStoredProfile: true)
        }
        #expect(!hidden.isEmpty)
        // Only the open window hides them: a closed one opens on the
        // live profile.
        for page in hidden {
            for (shown, stored) in [
                (true, true), (true, false), (false, true),
            ] {
                #expect(
                    SettingsWindowController.opens(
                        page,
                        shown: shown,
                        editingStored: stored
                    ) == !(shown && stored)
                )
            }
        }
    }
}
