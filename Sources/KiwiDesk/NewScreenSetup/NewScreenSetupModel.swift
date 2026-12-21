import Combine
import Foundation
import KiwiDeskCore

/// The New Screen Setup window's state (#3648): the pick, the
/// choice, the numbers on the screens, where the picked profile's
/// Spaces go (#3644) and the checkbox. Every answer goes through a
/// Core door; Later stores nothing, and runs what the window shows
/// for the session.
@MainActor
final class NewScreenSetupModel: ObservableObject {
    enum Choice: Hashable {
        case use, copy, new
    }

    let ask: NewScreenSetup
    /// What the suggestion running now changed, which the status
    /// line names; nil for the Standard and a known count.
    let change: ScreenOrder.Change?
    /// Every profile, by name (#3644 ▸ per-count default ruling 3).
    let profiles: [String]
    /// The Profile menu's pick; nil is the Standard Spaces.
    @Published private(set) var picked: String?
    @Published private(set) var choice: Choice
    @Published var alwaysUse = false
    /// The order the picture's profile numbers the screens in.
    @Published private(set) var order: ScreenOrder
    /// Where the picked profile's Spaces go, edits included; empty
    /// for the Standard, which lays itself out.
    @Published private(set) var arrangement: [SpaceID: ScreenSlotKey]
    /// Core's suggestion for the pick in `order`, which Restore
    /// Suggestion puts back.
    private(set) var suggestion: [SpaceID: ScreenSlotKey]
    /// The screen each of the pick's Spaces comes from.
    private(set) var homes: [SpaceID: ScreenOrder.Home] = [:]
    /// The pick's Spaces that follow the main screen.
    private(set) var followingMain: Set<SpaceID> = []
    /// The pick stores an arrangement for the connected count, so
    /// Use only renumbers (#3644 ▸ ruling 2026-12-03).
    private(set) var storesArrangement = false
    /// Set while `NewScreenSetupWindow.tallest` tries each choice, so
    /// the redraws it makes do not grow the window again, which
    /// would measure again, without end.
    private(set) var isMeasuring = false
    /// The picture's screens, recomputed where the pick, a number
    /// or a Space's screen changes — never per render, since each
    /// read reads the profile's file.
    @Published private(set) var screens: [NewScreenSetupScreen] = []
    @Published var failure: ProfileFailure?
    /// The answer landed, so its alert's OK closes the window: a
    /// second press of Copy… would make a second profile (#4089).
    var closesAfterFailure = false
    /// Copy… or New Profile… waiting on a name.
    @Published var naming = false
    @Published var newName = ""

    let core: KiwiCore
    let close: () -> Void
    /// The order the ask opened with, which already runs.
    let openedOrder: ScreenOrder

    init(ask: NewScreenSetup, core: KiwiCore, close: @escaping () -> Void) {
        self.ask = ask
        self.core = core
        self.close = close
        let names = core.newScreenSetupProfiles()
        profiles = names
        let suggested = ask.suggested.flatMap { names.contains($0) ? $0 : nil }
        picked = suggested
        choice = suggested == nil ? .new : .use
        let opened = core.newScreenSetupOrder(for: suggested)
        order = opened
        openedOrder = opened
        change = core.newScreenSetupChange(for: suggested, in: opened)
        let suggestion = core.newScreenSetupArrangement(
            for: suggested,
            in: opened
        )
        self.suggestion = suggestion
        arrangement = suggestion
        reread()
    }

    /// The choices the window offers.
    var choices: [Choice] {
        if isBound { return [.use] }
        return picked == nil ? [.new] : [.use, .copy, .new]
    }

    /// The ask after a Desktop binding's load: Use and Later only.
    var isBound: Bool { ask.boundDesktop != nil }

    var screenCount: Int { ask.screenCount }

    /// Whether the Profile menu takes a pick: not under New with a
    /// profile picked, whose row greys (#171), nor on a bound ask.
    var picksProfile: Bool {
        !isBound && !(choice == .new && picked != nil)
    }

    /// Picks a profile, nil the Standard: the pick shows its own
    /// numbers and suggestion, and edits drop without asking (#3644
    /// ▸ previews ruling 2). Refused where the menu greys, since a
    /// greyed `.menu` picker may still pick (gui.md).
    func pick(_ name: String?) {
        guard picksProfile, name != picked,
            name.map(profiles.contains) ?? true
        else { return }
        picked = name
        if name == nil {
            choice = .new
        } else if choice == .new {
            choice = .use
        }
        order = core.newScreenSetupOrder(for: name)
        restoreSuggestion()
    }

    /// A radio choice; the pick, its numbers and its edits stay,
    /// shown where the choice moves Spaces.
    func choose(_ next: Choice) {
        guard next != choice, choices.contains(next) else { return }
        choice = next
        redraw()
    }

    /// Runs `body` with `isMeasuring` set.
    func measuring<T>(_ body: () -> T) -> T {
        isMeasuring = true
        defer { isMeasuring = false }
        return body()
    }

    /// Gives the screen holding `current` the number `number`,
    /// swapping with the screen that held it, so every screen keeps
    /// one number. A Space keeps its number, so it follows it; an
    /// unedited arrangement takes the suggestion for the new order.
    func setNumber(_ number: Int, forScreenNumbered current: Int) {
        var fingerprints = order.fingerprints
        guard fingerprints.indices.contains(current - 1),
            fingerprints.indices.contains(number - 1)
        else { return }
        let edited = holdsEdits
        fingerprints.swapAt(current - 1, number - 1)
        order = ScreenOrder(fingerprints)
        suggestion = core.newScreenSetupArrangement(for: picked, in: order)
        if !edited { arrangement = suggestion }
        reread()
    }

    /// Moves `space` to the screen numbered `number`, slotted in
    /// declared order (#3644 ▸ data-model ruling 2); its own screen
    /// back is the undo. A Space following the main screen is
    /// pinned there (#3805).
    func move(_ space: SpaceID, toScreen number: Int) {
        guard movesSpaces, let key = order.key(number: number)
        else { return }
        arrangement[space] = key
        redraw()
    }

    /// Unpins `space`, which then follows the main screen (#3805).
    func followMain(_ space: SpaceID) {
        guard movesSpaces else { return }
        arrangement[space] = nil
        redraw()
    }

    /// Puts the pick's suggestion back, dropping every edit.
    func restoreSuggestion() {
        suggestion = core.newScreenSetupArrangement(for: picked, in: order)
        arrangement = suggestion
        reread()
    }

    /// Recomputes the picture and its captions' inputs.
    private func reread() {
        homes = core.newScreenSetupHomes(for: picked, in: order)
        storesArrangement = core.newScreenSetupStoresArrangement(
            for: picked,
            in: order
        )
        redraw()
    }

    private func redraw() {
        screens = core.newScreenSetupScreens(
            for: picked,
            in: order,
            arrangement: picked == nil ? nil : shownArrangement
        )
        followingMain = core.newScreenSetupFollowingMain(
            for: picked,
            in: order,
            arrangement: picked == nil ? nil : shownArrangement
        )
    }

    /// The checkbox's profile: the pick under Use, else the new one.
    var alwaysUseName: String? { choice == .use ? picked : nil }
}
