import Combine
import Foundation
import KiwiDeskCore

/// The New Screen Setup window's state (#3648): the pick, the
/// choice, the numbers on the screens and the checkbox. Every answer
/// goes through a Core door; Later stores nothing.
@MainActor
final class NewScreenSetupModel: ObservableObject {
    enum Choice: Equatable {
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
    @Published var failure: String?
    /// Copy… or New Profile… waiting on a name.
    @Published var naming = false
    @Published var newName = ""

    private let core: KiwiCore
    let close: () -> Void

    init(ask: NewScreenSetup, core: KiwiCore, close: @escaping () -> Void) {
        self.ask = ask
        self.core = core
        self.close = close
        let names = core.newScreenSetupProfiles()
        profiles = names
        otherCounts = names.isEmpty ? Self.otherCounts(core, ask) : []
        let suggested = ask.suggested.flatMap { names.contains($0) ? $0 : nil }
        picked = suggested ?? names.first
        // The Standard preselected: its own choice, the row greyed.
        choice = suggested == nil ? .new : .use
        order = core.newScreenSetupOrder(for: suggested)
    }

    /// The ask after a Desktop binding's load: Use and Later only.
    var isBound: Bool { ask.boundDesktop != nil }

    /// The profile whose numbers the picture shows; nil for the
    /// Standard.
    var shown: String? { choice == .new ? nil : picked }

    var screens: [NewScreenSetupScreen] {
        core.newScreenSetupScreens(for: shown, in: order)
    }

    var screenCount: Int { ask.screenCount }

    func pick(_ name: String) {
        guard profiles.contains(name), name != picked else { return }
        picked = name
        if choice != .new { order = core.newScreenSetupOrder(for: name) }
    }

    func choose(_ next: Choice) {
        guard next != choice, next == .new || picked != nil else { return }
        let wasNew = choice == .new
        choice = next
        if wasNew != (next == .new) {
            order = core.newScreenSetupOrder(for: shown)
        }
    }

    /// Gives `display` `number`, swapping with the screen that held
    /// it, so every screen keeps one number.
    func setNumber(_ number: Int, for display: Display) {
        var fingerprints = order.fingerprints
        guard
            let from = fingerprints.firstIndex(of: display.fingerprint),
            fingerprints.indices.contains(number - 1)
        else { return }
        fingerprints.swapAt(from, number - 1)
        order = ScreenOrder(fingerprints)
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

    private func run(_ act: () throws -> Any) {
        do {
            _ = try act()
            close()
        } catch {
            failure = NewScreenSetupWords.failed(error)
        }
    }

    private static func otherCounts(
        _ core: KiwiCore,
        _ ask: NewScreenSetup
    ) -> [(count: Int, names: [String])] {
        let all = core.profiles.allProfiles().filter {
            $0.monitorCount > 0 && $0.monitorCount != ask.screenCount
        }
        return Dictionary(grouping: all, by: \.monitorCount)
            .map { ($0.key, $0.value.map(\.name).sorted()) }
            .sorted { $0.count < $1.count }
    }
}
