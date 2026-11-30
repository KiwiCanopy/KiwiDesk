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
    /// Every profile, by name (#3644 ▸ per-count default ruling 3).
    let profiles: [String]
    /// The Profile menu's pick; nil is the Standard setup.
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
    /// The picture's screens, recomputed where the pick, a number
    /// or a Space's screen changes — never per render, since each
    /// read reads the profile's file.
    @Published private(set) var screens: [NewScreenSetupScreen] = []
    @Published var failure: String?
    /// Copy… or New Profile… waiting on a name.
    @Published var naming = false
    @Published var newName = ""

    private let core: KiwiCore
    let close: () -> Void
    /// The order the ask opened with, which already runs.
    private let openedOrder: ScreenOrder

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

    /// A radio choice; the pick, its numbers and its edits stay.
    func choose(_ next: Choice) {
        guard next != choice, choices.contains(next) else { return }
        choice = next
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
        let edited = isEdited
        fingerprints.swapAt(current - 1, number - 1)
        order = ScreenOrder(fingerprints)
        suggestion = core.newScreenSetupArrangement(for: picked, in: order)
        if !edited { arrangement = suggestion }
        reread()
    }

    /// Moves `space` to the screen numbered `number`, slotted in
    /// declared order (#3644 ▸ data-model ruling 2); its own screen
    /// back is the undo. A Space following the main screen stays.
    func move(_ space: SpaceID, toScreen number: Int) {
        guard movesSpaces, !followingMain.contains(space),
            let key = order.key(number: number),
            arrangement[space] != key
        else { return }
        arrangement[space] = key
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
        followingMain = core.newScreenSetupFollowingMain(for: picked)
        redraw()
    }

    private func redraw() {
        screens = core.newScreenSetupScreens(
            for: picked,
            in: order,
            arrangement: picked == nil ? nil : arrangement
        )
    }

    /// The checkbox's profile: the pick under Use, else the new one.
    var alwaysUseName: String? { choice == .use ? picked : nil }

    /// Later: runs what the window shows, edits included, for the
    /// session alone (#3644 ▸ previews ruling 1); what the ask
    /// opened with already runs.
    func later() {
        guard
            picked != ask.suggested || order != openedOrder || isEdited
        else { return close() }
        let name = picked
        let chosen = name == nil ? nil : arrangement
        run {
            try core.laterForNewScreens(
                named: name,
                order: order,
                arrangement: chosen
            )
        }
    }

    /// The primary button: Use answers at once; Copy… and New
    /// Profile… ask a name first.
    func primary() {
        switch choice {
        case .use:
            guard let picked else { return }
            let chosen = arrangement
            run {
                try core.useForNewScreens(
                    named: picked,
                    order: order,
                    arrangement: chosen,
                    alwaysUse: alwaysUse && !isBound
                )
            }
        case .copy, .new:
            newName = ""
            naming = true
        }
    }

    /// The name alert's Save. Copy… starts with the arrangement the
    /// window shows (#3644 ▸ previews ruling 4); New Profile… lays
    /// out the Standard, numbered left to right where a profile's
    /// numbers are what the greyed picture shows.
    func confirmName() {
        let name = newName
        newName = ""
        switch choice {
        case .use: return
        case .copy:
            guard let picked else { return }
            let chosen = arrangement
            run {
                try core.copyForNewScreens(
                    of: picked,
                    named: name,
                    order: order,
                    arrangement: chosen,
                    alwaysUse: alwaysUse
                )
            }
        case .new:
            let standard =
                picked == nil ? order : core.newScreenSetupOrder(for: nil)
            run {
                try core.newProfileForNewScreens(
                    named: name,
                    order: standard,
                    alwaysUse: alwaysUse
                )
            }
        }
    }

    /// Closes on success, and on screens that changed since the ask,
    /// whose report owes its own answer; any other refusal stays to
    /// say why.
    private func run(_ act: () throws -> Any) {
        do {
            _ = try act()
            close()
        } catch NewScreenSetupRefusal.screensChanged {
            close()
        } catch {
            failure = NewScreenSetupWords.failed(error)
        }
    }
}
