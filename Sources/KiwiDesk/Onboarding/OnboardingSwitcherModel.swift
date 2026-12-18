import KiwiDeskCore
import SwiftUI

/// The tour's ⌘⇥ question (#3952). Yes is marked, and nothing is
/// written before Continue.
@MainActor
@Observable
final class OnboardingSwitcherModel {
    /// The answer marked when the page comes up.
    static let marked = SwitcherChord.commandTab
    /// The marked answer; Back and a return keep it.
    var choice = marked
    /// macOS refused the keyboard tap, so ⌘⇥ stays with it.
    private(set) var refused = false

    /// Whether this Mac still owes the question
    /// (`SwitcherQuestion`).
    var owed: () -> Bool = { false }
    /// Whether the shortcuts are still the seed's to move, asked as
    /// the page comes up (`KiwiCore.switcherChord`).
    var offered: () -> Bool = { false }
    /// Moves the shortcut (`KiwiCore.moveSwitcher`).
    var answer: (SwitcherChord) -> SwitcherChordMove = { _ in
        .unavailable
    }
    var onAnswered: () -> Void = {}

    /// Continue: a refusal keeps the page up, No marked and Yes
    /// greyed with its reason. A file that took no write holds
    /// nobody on the page: Settings shows the chord in force.
    func commit(then goOn: () -> Void) {
        guard answer(choice) != .refused else {
            refused = true
            choice = .seeded
            return
        }
        onAnswered()
        goOn()
    }

    func reset() {
        choice = Self.marked
        refused = false
    }
}
