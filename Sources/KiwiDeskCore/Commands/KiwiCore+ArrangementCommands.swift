import Foundation

/// The verbs that rename or move what the live profile stores
/// (#4362). Each writes the profile's file at once and moves live with
/// it, as Settings' own Save of the same act; the renames reach the
/// rules, shortcuts and gestures through `carryRename`.
extension KiwiCore {
    /// CLI only (`cliOnly`): each writes a file, which an `init.lua`
    /// running on every load has no business doing.
    nonisolated public static let renameSpaceCommand = "rename_space"
    nonisolated public static let moveSpaceCommand = "move_space"
    nonisolated public static let renameLineupCommand = "rename_lineup"
    nonisolated public static let moveLineupCommand = "move_lineup"

    func arrangementCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        if command == "reset_space_overrides" {
            return resetSpaceOverrides(args)
        }
        guard isGuiManaged else {
            return .fail("init.lua owns the settings; edit it instead")
        }
        if let refusal = newerFileRefusal(command) { return refusal }
        guard let name = profiles.currentName,
            let profile = try? profiles.read(name: name)
        else { return .fail(ProfileScopeRefusal.noProfile.description) }
        guard let old = args.first?.stringValue, !old.isEmpty else {
            return .fail("expected a name")
        }
        switch command {
        case Self.moveSpaceCommand:
            return moveSpace(SpaceID(old), args, in: profile)
        case Self.moveLineupCommand:
            return moveLineup(old, args, in: profile)
        default:
            break
        }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        let typed = args.count > 1 ? args[1].stringValue : nil
        let new = typed?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let new, !new.isEmpty else {
            return .fail("expected a new name")
        }
        return command == Self.renameSpaceCommand
            ? renameSpace(SpaceID(old), to: SpaceID(new), in: profile)
            : renameLineup(old, to: new, in: profile)
    }

    /// Asked ahead of the live profile's read, which a newer file
    /// fails as if no profile were live. A move needs that one alone.
    private func newerFileRefusal(_ command: String) -> CommandResponse? {
        let moves = [Self.moveSpaceCommand, Self.moveLineupCommand]
        guard moves.contains(command) else {
            do { try refuseNewerFiles() } catch {
                return .fail("nothing was renamed: \(error)")
            }
            return nil
        }
        guard let live = profiles.currentName,
            let latch = profileWriteLatch(live)
        else { return nil }
        return .fail("nothing was moved: \(latch)")
    }

    /// Why a rename refuses beside unsaved edits.
    static let unsavedDraft =
        "Settings has unsaved changes; save or discard them first"

    // MARK: - Spaces

    private func renameSpace(
        _ old: SpaceID,
        to new: SpaceID,
        in profile: Profile
    ) -> CommandResponse {
        if let refusal = storedSpaceRefusal(old, in: profile) {
            return refusal
        }
        guard new != old else { return .ok() }
        guard state.workspaces[new] == nil, state.heldSpaces[new] == nil,
            !profile.declaredSpaces.contains(new)
        else { return .fail("space \(new.raw) already exists") }
        let edit = LiveProfileEdit.renameSpace(old, to: new)
        return renaming(edit) {
            renameLiveSpaces([old: new])
            tiler.settings.renameSpace(from: old, to: new)
            lineups.rewrite { $0.renameSpace(from: old, to: new) }
            state.appRules = state.appRules.mapValues {
                $0 == old ? new : $0
            }
            state.titledAppRules.rename(old, to: new)
            renameLiveGestures {
                SpaceLuaArg.renamed($0, from: old.raw, to: new.raw)
            }
            syncGuiSpacesToLive()
        } carrying: {
            $0.spaces = [old]
            $0.renameSpace(from: old, to: new)
        } settling: {
            retile(pass: .apply)
            emitSpaceChange()
        }
    }

    /// Why `space` is not the live profile's own to rename or move.
    private func storedSpaceRefusal(
        _ space: SpaceID,
        in profile: Profile
    ) -> CommandResponse? {
        guard !profile.orderedSpaces.contains(space) else { return nil }
        guard state.workspaces[space] != nil else {
            return .fail("unknown space: \(space.raw)")
        }
        return .fail(
            "space \(space.raw) is not stored in profile \(profile.name)"
        )
    }

    private func moveSpace(
        _ space: SpaceID,
        _ args: [JSONValue],
        in profile: Profile
    ) -> CommandResponse {
        if let refusal = storedSpaceRefusal(space, in: profile) {
            return refusal
        }
        let others = profile.orderedSpaces.filter { $0 != space }
        guard let place = Self.place(args, among: others.count + 1) else {
            return .fail("expected a position from 1 to \(others.count + 1)")
        }
        let after = place == 0 ? nil : others[place - 1]
        guard
            writeThroughLiveProfile(
                .moveSpace(space, after: after),
                applying: {
                    let live = state.workspaces.allSpaces.map(\.id)
                    state.workspaces.reorder(
                        matching: live.moving(space, after: after)
                    )
                    syncGuiSpacesToLive()
                }
            )
        else { return .fail(ProfileScopeRefusal.notWritten.description) }
        updateBars()
        emitSpaceChange()
        return .ok()
    }

    // MARK: - Lineups

    private func renameLineup(
        _ old: String,
        to new: String,
        in profile: Profile
    ) -> CommandResponse {
        if let refusal = storedLineupRefusal(old, in: profile) {
            return refusal
        }
        guard new != old else { return .ok() }
        guard lineups.isFree(new), profile.lineups?.named(new) == nil else {
            return .fail("a lineup named \(new) already exists")
        }
        return renaming(.renameLineup(old, to: new)) {
            lineups.stored = lineups.stored.renaming(old, to: new)
            followRenames([LineupRename(from: old, to: new)])
            renameLiveGestures {
                LineupLuaArg.renamed($0, from: old, to: new)
            }
        } carrying: {
            $0.lineups = profile.lineups ?? []
            $0.renameLineup(from: old, to: new)
        } settling: {
            settleLineup()
            repaintLineupCell()
        }
    }

    /// Why `name` is not the live profile's own lineup to change.
    private func storedLineupRefusal(
        _ name: String,
        in profile: Profile
    ) -> CommandResponse? {
        if lineups.defined.named(name) != nil {
            return .fail("define_lineup declares \(name); change it there")
        }
        if lineups.isTemporary(name) {
            return .fail("\(name) is a temporary lineup, which no profile has")
        }
        guard profile.lineups?.named(name) != nil,
            !lineups.deleted.contains(name)
        else { return .fail("no lineup named \(name)") }
        return nil
    }

    private func moveLineup(
        _ name: String,
        _ args: [JSONValue],
        in profile: Profile
    ) -> CommandResponse {
        if let refusal = storedLineupRefusal(name, in: profile) {
            return refusal
        }
        let count = profile.lineups?.peers(of: name).count ?? 0
        guard let place = Self.place(args, among: count) else {
            return .fail("expected a position from 1 to \(count)")
        }
        guard
            writeThroughLiveProfile(
                .moveLineup(name, to: place),
                applying: {
                    lineups.stored = lineups.stored.moving(name, to: place)
                }
            )
        else { return .fail(ProfileScopeRefusal.notWritten.description) }
        settleLineup()
        repaintLineupCell()
        return .ok()
    }

    // MARK: - Shared

    /// The second argument, a position from 1, as an index below
    /// `count`.
    private static func place(_ args: [JSONValue], among count: Int) -> Int? {
        guard args.count > 1, let place = args[1].intValue,
            (1...max(count, 1)).contains(place)
        else { return nil }
        return place - 1
    }

    /// Writes `edit`, moves live with it, then carries the rename into
    /// the rules, shortcuts and gestures; the answer names the
    /// profiles those reached.
    private func renaming(
        _ edit: LiveProfileEdit,
        applying: () -> Void,
        carrying: (inout GuiConfig) -> Void,
        settling: () -> Void
    ) -> CommandResponse {
        let carried: (snapshot: RuleReachSnapshot, reached: [String])
        do {
            carried = try carryRename(carrying)
        } catch {
            return .fail("nothing was renamed: \(error)")
        }
        guard writeThroughLiveProfile(edit, applying: applying) else {
            return .fail(ProfileScopeRefusal.notWritten.description)
        }
        defer { settling() }
        do {
            try saveRuleReach(carried.snapshot, origin: .outside)
            return Self.renamed(reaching: carried.reached)
        } catch {
            return .fail(
                "renamed, but its rules and shortcuts still name the old "
                    + "one: \(error)"
            )
        }
    }

    /// A rename's answer, in `keep_settings`' own words.
    static func renamed(reaching profiles: [String]) -> CommandResponse {
        .ok(
            .object([
                "rule_profiles": .array(profiles.map { .string($0) })
            ])
        )
    }

    /// `reset_space_overrides(space [, layout])`: the Space's own
    /// layout values go for the session, one layout's or all; its own
    /// gaps, minimum size and Maximize rows stay, as in Settings.
    private func resetSpaceOverrides(_ args: [JSONValue]) -> CommandResponse {
        guard let raw = args.first?.stringValue else {
            return .fail("expected space id")
        }
        let space = SpaceID(raw)
        guard state.workspaces[space] != nil else {
            return .fail("unknown space: \(raw)")
        }
        let old = tiler.settings
        var new = old
        if args.count > 1 {
            guard let mode = args[1].stringValue.flatMap(LayoutMode.init),
                mode != .floating
            else {
                let modes = TilingSettings.overridableLayouts
                return .fail(
                    "expected "
                        + modes.map(\.rawValue).joined(separator: "|")
                )
            }
            new.resetOverride(mode, for: space)
        } else {
            new.resetAllLayoutOverrides(for: space)
        }
        guard new != old else { return .ok() }
        settingMasterCount { tiler.settings = new }  // #4236
        // A dragged size would hide the reset (#2411).
        clearSessionShadows(from: old, to: new)
        retile(pass: .apply)
        return .ok()
    }
}
