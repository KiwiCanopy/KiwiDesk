import Foundation

/// The config reload's entry, and the live modes a Settings Save
/// keeps across it (#3987).
extension KiwiCore {
    /// Loads (or reloads) init.lua into a fresh VM. A load rewrites
    /// Spaces no user act chose, so it clears their undo history
    /// rather than recording (#3515).
    public func loadConfig() {
        loadConfig(keeping: [:])
    }

    /// `loadConfig`, putting `kept` modes back after the reload's
    /// reset (#3987). Internal: `saveGuiConfig` is its one keeper.
    func loadConfig(keeping kept: [SpaceID: LayoutMode]) {
        // A reload with no profile live rearranges silently (#4116).
        sendingSpaceChangeIfRearranged {
            recordingLayoutStep("config", undoable: false) {
                loadConfigBody(kept)
            }
        }
        settleLineup()  // #3821: once, on all the run declared
        settleLayouts()  // #3989: likewise each layout it changed
        scheduleLookSettle()  // #3924: a launch on defaults writes none
    }

    /// Whether a reload resets `id`'s mode. A held or temporary
    /// Space's mode is its own, never the config's (#1507, #1790).
    func configResetsMode(
        of id: SpaceID,
        temporaries: Set<SpaceID>
    ) -> Bool {
        state.heldSpaces[id] == nil && !temporaries.contains(id)
    }

    /// The live mode of every Space a reload resets, `edited` left
    /// out: what the reload must not end (#3987).
    func modesToKeep(
        except edited: Set<SpaceID>
    ) -> [SpaceID: LayoutMode] {
        let temporaries = Set(liveTemporarySpaces)
        var kept: [SpaceID: LayoutMode] = [:]
        for space in state.workspaces.allSpaces
        where !edited.contains(space.id)
            && configResetsMode(of: space.id, temporaries: temporaries)
        {
            kept[space.id] = space.mode
        }
        return kept
    }

    /// Puts back each kept mode the reload changed, on the Spaces
    /// that still exist. Residue: the reset has dropped their
    /// session sizes (#458), and a kept track Space re-enters with
    /// a fresh track seed (#437).
    func restoreKeptModes(_ kept: [SpaceID: LayoutMode]) {
        for (id, mode) in kept
        where state.workspaces[id].map({ $0.mode != mode }) == true {
            setSpaceMode(id, mode, keepingSizes: true)
        }
    }
}
