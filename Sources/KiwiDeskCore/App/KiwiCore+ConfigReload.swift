import Foundation

/// What a caller hands a reload besides the reload itself; each
/// runs at its one fixed point, never a caller's own order (#4009).
enum ConfigLoadInput {
    /// A config whose profile-scoped state goes on top once the
    /// reload's tail has run, the layout settle held across both,
    /// since the reload's reset is no change (#3989).
    case overlaying(GuiConfig)
    /// Every live mode outlasts the reload but these Spaces'
    /// (#3987); an empty set keeps every one.
    case keepingModesExcept(Set<SpaceID>)
}

/// What a reload that keeps a Space's layout puts back: the mode, and
/// the shared columns its reset ends (#4619).
struct KeptLayout {
    var mode: LayoutMode
    var columns: [WindowID: ColumnID]
}

/// The config reload's entries, and the live modes a Settings Save
/// keeps across it (#3987).
extension KiwiCore {
    /// Loads (or reloads) init.lua into a fresh VM. A load rewrites
    /// Spaces no user act chose, so it clears their undo history
    /// rather than recording (#3515).
    public func loadConfig() {
        reload(keeping: [:])
    }

    /// `loadConfig` with a caller's input (`ConfigLoadInput`): a
    /// backup restore and a gui adoption overlay, a Settings Save
    /// keeps modes.
    func loadConfig(_ input: ConfigLoadInput) {
        switch input {
        case .overlaying(let config):
            holdLayoutSettle()
            defer { releaseLayoutSettle() }
            reload(keeping: [:])
            applyProfileScopedState(from: config)
        case .keepingModesExcept(let edited):
            reload(keeping: modesToKeep(except: edited))
        }
    }

    /// The reload, putting `kept` modes back after its reset.
    private func reload(keeping kept: [SpaceID: KeptLayout]) {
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
    ) -> [SpaceID: KeptLayout] {
        let temporaries = Set(liveTemporarySpaces)
        var kept: [SpaceID: KeptLayout] = [:]
        for space in state.workspaces.allSpaces
        where !edited.contains(space.id)
            && configResetsMode(of: space.id, temporaries: temporaries)
        {
            kept[space.id] = KeptLayout(
                mode: space.mode,
                columns: state.allColumns(of: space.id)
            )
        }
        return kept
    }

    /// Puts back each kept mode the reload changed, on the Spaces
    /// that still exist. Residue: the reset has dropped their
    /// session sizes (#458), and a kept track Space re-enters with
    /// a fresh track seed (#437).
    func restoreKeptModes(_ kept: [SpaceID: KeptLayout]) {
        for (id, layout) in kept {
            guard let mode = state.workspaces[id]?.mode else { continue }
            if mode != layout.mode {
                setSpaceMode(id, layout.mode, keepingSizes: true)
            }
            state.adoptColumns(layout.columns, in: id)
        }
    }
}
