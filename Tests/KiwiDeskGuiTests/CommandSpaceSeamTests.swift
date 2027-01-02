import Foundation
import Testing

/// Every place Core brings a Space into being, and which layout it
/// starts with (#4530). A command makes its Space through
/// `ensureCommandSpace`, or it ignores `set_new_space_mode`; the rest
/// restore, declare or stand in for a Space and say its layout
/// themselves. It counts per file, and it cannot see a filing that
/// makes its target as it adds the window: that is
/// `NewSpaceModeTests`'.
@Suite("Command Space seam (#4530)", .tags(.census))
struct CommandSpaceSeamTests {
    private let direct: [String: Int] = [
        // The door itself.
        "Commands/KiwiCore+SpaceCreation.swift": 1,
        // A config's own Spaces, whose layout the config writes next.
        "App/KiwiCore+GuiConfig.swift": 2,
        "App/KiwiCore+GuiSpaces.swift": 1,
        "App/KiwiCore+Reset.swift": 1,
        "Profiles/KiwiCore+ProfileResolution.swift": 2,
        // A screen's stand-in, in the layout that suits it.
        "Profiles/KiwiCore+EmptyDisplayHeal.swift": 2,
        // A Space that comes back, in the layout it had.
        "Profiles/KiwiCore+HeldSpaceRow.swift": 1,
        "Profiles/KiwiCore+HeldSpaces.swift": 2,
        "Profiles/KiwiCore+TemporarySpaceBoot.swift": 1,
        // The model: the declaration, and the writes that need one.
        "State/StateCoordinator.swift": 1,
        "State/WorkspaceManager.swift": 6,
        "State/WorkspaceManager+Add.swift": 2,
        "State/WorkspaceManager+Displays.swift": 1,
        "State/WorkspaceManager+Placements.swift": 1,
    ]

    /// Its declaration, and one call per door.
    private let doors: [String: Int] = [
        "App/KiwiCore+GoneReason.swift": 1,
        "Commands/KiwiCore+DesktopMoveAway.swift": 1,
        "Commands/KiwiCore+DesktopMoveSpace.swift": 1,
        "Commands/KiwiCore+NewSpace.swift": 1,
        "Commands/KiwiCore+SetMode.swift": 1,
        "Commands/KiwiCore+SpaceCommands.swift": 1,
        "Commands/KiwiCore+SpaceCreation.swift": 1,
        "Commands/KiwiCore+SpaceDisplayCommands.swift": 3,
        "Commands/KiwiCore+SpaceLifecycleCommands.swift": 1,
        "Commands/KiwiCore+SpaceSwitch.swift": 1,
    ]

    private func census(_ needle: String) throws -> [String: Int] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let prefix = root.path + "/"
        var found: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let hits = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            ).occurrences(of: needle)
            guard hits > 0 else { continue }
            found[String(file.path.dropFirst(prefix.count))] = hits
        }
        return found
    }

    @Test("a Space made past the door says why")
    func directMakersAreListed() throws {
        #expect(try census("ensureSpace(") == direct)
    }

    @Test("every command door goes through it")
    func doorsAreListed() throws {
        #expect(try census("ensureCommandSpace(") == doors)
    }
}
