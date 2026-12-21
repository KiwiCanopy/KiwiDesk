import Foundation

/// The config reload's one entry: a caller passes its inputs, never
/// its own order of steps (#4009), and the live modes a Settings
/// Save keeps across it (#3987).
extension KiwiCore {
    /// Loads (or reloads) init.lua into a fresh VM. A load rewrites
    /// Spaces no user act chose, so it clears their undo history
    /// rather than recording (#3515).
    public func loadConfig() {
        loadConfig(overlaying: nil, keepingModesExcept: nil)
    }

    /// `loadConfig` with a caller's inputs, at fixed points:
    /// - `overlay`: a config whose profile-scoped state goes on
    ///   top once the reload's tail has run, the layout settle
    ///   held across both, since the reload's reset is no change
    ///   (#3989). A backup restore and a gui adoption pass one.
    /// - `edited`: every live mode outlasts the reload but these
    ///   Spaces' (#3987); nil keeps none. A Settings Save passes it.
    /// The two never meet: an overlay sets every listed mode.
    func loadConfig(
        overlaying overlay: GuiConfig?,
        keepingModesExcept edited: Set<SpaceID>?
    ) {
        assert(overlay == nil || edited == nil)
        let kept = edited.map { modesToKeep(except: $0) } ?? [:]
        if overlay != nil { holdLayoutSettle() }
        defer { if overlay != nil { releaseLayoutSettle() } }
        // A reload with no profile live rearranges silently (#4116).
        sendingSpaceChangeIfRearranged {
            recordingLayoutStep("config", undoable: false) {
                loadConfigBody(kept)
            }
        }
        settleLineup()  // #3821: once, on all the run declared
        settleLayouts()  // #3989: likewise each layout it changed
        scheduleLookSettle()  // #3924: a launch on defaults writes none
        if let overlay { applyProfileScopedState(from: overlay) }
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
