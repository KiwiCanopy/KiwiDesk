import Combine
import Foundation
import KiwiDeskCore

/// The New Screen Setup window's state (#3648): the pick, the
/// choice, the numbers on the screens and the checkbox. Every answer
/// goes through a Core door; Later stores nothing, and runs what the
/// window shows for the session (#3644).
@MainActor
final class NewScreenSetupModel: ObservableObject {
    enum Choice: Hashable {
        case use, copy, new
    }

    let ask: NewScreenSetup
    /// Every profile saved for this many screens.
    let profiles: [String]
    /// Profiles of other counts, by count — shown greyed only where
    /// no same-count profile exists (Sitting A ruling 5).
    let otherCounts: [(count: Int, names: [String])]
    @Published private(set) var picked: String?
    @Published private(set) var choice: Choice
    @Published var alwaysUse = false
    @Published private(set) var order: ScreenOrder
    /// The picture's screens, recomputed where the pick, the choice
    /// or a number changes — never per render, since each read
    /// reads the profile's file.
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
        otherCounts = names.isEmpty ? core.newScreenSetupOtherCounts() : []
        let suggested = ask.suggested.flatMap { names.contains($0) ? $0 : nil }
        picked = suggested ?? names.first
        // The Standard preselected: its own choice, the row greyed.
        choice = suggested == nil ? .new : .use
        let opened = core.newScreenSetupOrder(for: suggested)
        order = opened
        openedOrder = opened
        redraw()
    }

    /// Later: what runs is what the window shows, for the session
    /// alone; the preselection unchanged already runs.
    func later() {
        guard shown != ask.suggested || order != openedOrder else {
            return close()
        }
        run { try core.laterForNewScreens(named: shown, order: order) }
    }

    /// The choices the window offers.
    var choices: [Choice] {
        if isBound { return [.use] }
        return picked == nil ? [.new] : [.use, .copy, .new]
    }

    /// The ask after a Desktop binding's load: Use and Later only.
    var isBound: Bool { ask.boundDesktop != nil }

    /// The profile whose numbers the picture shows; nil for the
    /// Standard.
    var shown: String? { choice == .new ? nil : picked }

    private func redraw() {
        screens = core.newScreenSetupScreens(for: shown, in: order)
    }

    var screenCount: Int { ask.screenCount }

    /// Picks a same-count profile; refused while New is chosen, since
    /// a greyed `.menu` picker may still pick (gui.md).
    func pick(_ name: String) {
        guard choice != .new, profiles.contains(name), name != picked
        else { return }
        picked = name
        order = core.newScreenSetupOrder(for: name)
        redraw()
    }

    func choose(_ next: Choice) {
        guard next != choice, next == .new || picked != nil else { return }
        let wasNew = choice == .new
        choice = next
        if wasNew != (next == .new) {
            order = core.newScreenSetupOrder(for: shown)
        }
        redraw()
    }

    /// Gives the screen holding `current` the number `number`,
    /// swapping with the screen that held it, so every screen keeps
    /// one number. Keyed by number, so a twin moves itself.
    func setNumber(_ number: Int, forScreenNumbered current: Int) {
        var fingerprints = order.fingerprints
        guard fingerprints.indices.contains(current - 1),
            fingerprints.indices.contains(number - 1)
        else { return }
        fingerprints.swapAt(current - 1, number - 1)
        order = ScreenOrder(fingerprints)
        redraw()
    }

    /// The checkbox's profile: the pick under Use, else the new one.
    var alwaysUseName: String? { choice == .use ? picked : nil }

    /// The primary button: Use answers at once; Copy… and New
    /// Profile… ask a name first.
    func primary() {
        switch choice {
        case .use:
            guard let picked else { return }
            run {
                try core.useForNewScreens(
                    named: picked,
                    order: order,
                    alwaysUse: alwaysUse && !isBound
                )
            }
        case .copy, .new:
            newName = ""
            naming = true
        }
    }

    /// The name alert's Save.
    func confirmName() {
        let name = newName
        newName = ""
        switch choice {
        case .use: return
        case .copy:
            guard let picked else { return }
            run {
                try core.copyForNewScreens(
                    of: picked,
                    named: name,
                    order: order,
                    alwaysUse: alwaysUse
                )
            }
        case .new:
            run {
                try core.newProfileForNewScreens(
                    named: name,
                    order: order,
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
