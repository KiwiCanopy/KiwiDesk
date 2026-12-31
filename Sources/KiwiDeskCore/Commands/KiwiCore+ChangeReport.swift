import Foundation

/// The change report a socket request may ask for (#1685): what
/// it touched is a diff of the keep document around `execute`,
/// never a per-verb list, so a new setter of a value the document
/// carries reports itself; every leaf is then judged by the one
/// `KeepJudge`.
extension KiwiCore {
    /// Answers a socket request, with a `ChangeReport` where it
    /// asks. A load reports what it changed like any command; its
    /// leaves come back stored.
    func answer(_ request: CommandRequest) -> CommandResponse {
        let args = request.args ?? []
        guard request.reportChanges == true else {
            return execute(request.command, args: args)
        }
        let before = keepDocument
        var response = execute(request.command, args: args)
        let after = keepDocument
        let watched = (request.keepWatch ?? []).compactMap(
            KeepPointer.path(_:)
        )
        // A caller that holds an arrangement leaf hears that this very
        // command moved it, or takes it for something else's change.
        let touched = KeepFamily.withoutFollowers(
            KeepFamily.diff(before, after),
            own: KeepFamily.own(in: self)
        ).filter { path in
            Self.isSettledLeaf(path, before, after)
                || path.first == KeepRoot.arrangement
                    && watched.contains(path)
        }
        var judge =
            touched.isEmpty && watched.isEmpty
            ? nil
            : keepJudge(
                live: after,
                judging: touched + watched
            )
        // The diff proves the touched ones; a caller watches only ids
        // an earlier report gave it.
        judge?.pathsAreReported = true
        response.changes = ChangeReport(
            profile: profiles.currentName,
            touched: touched.compactMap { judge?.verdict(of: $0) },
            watched: watched.compactMap { judge?.verdict(of: $0) }
        )
        return response
    }

    /// The live values a keep can name: the settings as their file
    /// stores them, each live Space's layout, the app-wide values by
    /// their `gui.json` groups, the arrangement (`KeepArrangement`),
    /// and what a profile may own (`KeepFamily`). `get_settings`
    /// (#2782) reads it back too.
    var keepDocument: JSONValue {
        var modes: [String: JSONValue] = [:]
        for space in state.workspaces.allSpaces {
            modes[space.id.raw] = .string(space.mode.rawValue)
        }
        var document: [String: JSONValue] = [
            KeepRoot.settings: tiler.settings.keepJSON ?? .null,
            KeepRoot.spaceModes: .object(modes),
            KeepRoot.appWide: appWide.groupsJSON,
            KeepRoot.arrangement: liveKeepArrangement.json,
        ]
        document.merge(KeepFamily.document { $0.live(self) }) { $1 }
        return .object(document)
    }

    /// A Space made or dropped is no change of its layout: such a
    /// leaf counts only where the Space is on both sides. Nor is a
    /// dropped Space one of its pin, or of the fallback or lineup
    /// that lost it; a rename puts a new name in and is one.
    private static func isSettledLeaf(
        _ path: [String],
        _ before: JSONValue,
        _ after: JSONValue
    ) -> Bool {
        func isLive(_ space: SpaceID, _ document: JSONValue) -> Bool {
            let mode = [KeepRoot.spaceModes, space.raw]
            return KeepPointer.value(at: mode, in: document) != nil
        }
        if path.first == KeepRoot.arrangement {
            if KeepArrangement.isPin(path) {
                return isLive(SpaceID(path[2]), after)
            }
            let old = KeepArrangement.spaces(at: path, in: before)
            let new = KeepArrangement.spaces(at: path, in: after)
            let lostOne = old.contains {
                isLive($0, before) && !isLive($0, after)
            }
            return !lostOne || !new.isSubset(of: old)
        }
        guard path.first == KeepRoot.spaceModes else { return true }
        return KeepPointer.value(at: path, in: before) != nil
            && KeepPointer.value(at: path, in: after) != nil
    }

    /// The one reading of both sides a report judges against, taken
    /// once: the stored profile is read only here, and only where a
    /// leaf is to be judged — a caller holding leaves, never the
    /// switch path (profiles-change-report.md ▸ A change report reads one
    /// judgement, beside #1245).
    /// `paths` are the leaves to be judged: the rule snapshot — every
    /// profile and `gui.json` — is read only where a rule leaf is among
    /// them, and `gui.json`'s app-wide groups only where one of those
    /// is.
    func keepJudge(
        live: JSONValue? = nil,
        judging paths: [[String]]
    ) -> KeepJudge {
        let judgingRules = paths.contains(where: Self.isRulePath)
        let judgingAppWide = paths.contains {
            $0.first == KeepRoot.appWide
        }
        let managed = isGuiManaged
        let stored =
            managed
            ? profiles.currentName.flatMap { try? profiles.read(name: $0) }
            : nil
        var storedDoc: JSONValue?
        var storedOwn: Set<[String]> = []
        let rules =
            judgingRules ? ruleReachSnapshot(reading: stored) : nil
        if let stored {
            var modes: [String: JSONValue] = [:]
            for id in stored.declaredSpaces {
                let mode = stored.spaceModes[id] ?? .bsp
                modes[id.raw] = .string(mode.rawValue)
            }
            var doc: [String: JSONValue] = [
                KeepRoot.settings: resolvedSettings(of: stored).keepJSON
                    ?? .null,
                KeepRoot.spaceModes: .object(modes),
            ]
            if paths.contains(where: { $0.first == KeepRoot.arrangement }) {
                doc[KeepRoot.arrangement] =
                    storedKeepArrangement(of: stored).json
            }
            // The rules as the files resolve them, from the one
            // snapshot the owner is judged by too (#1685 ▸ 6c).
            if let rules, let page = profiles.currentName {
                doc.merge(
                    KeepFamily.document { $0.stored(rules, page) }
                ) { $1 }
                storedOwn = KeepFamily.own { $0.stored(rules, page) }
            }
            storedDoc = .object(doc)
        }
        return KeepJudge(
            guiManaged: managed,
            profile: stored,
            follows: stored.map(followsSharedLook) ?? false,
            live: live ?? keepDocument,
            stored: storedDoc,
            storedShared: rules.map(KeepJudge.sharedDocument),
            storedAppWide: managed && judgingAppWide
                ? guiConfigStore.load()?.appWide.map {
                    .object([KeepRoot.appWide: $0.groupsJSON])
                } : nil,
            hasLensFade: appWide.visionLenses.contains {
                $0 != $0.settingsDrawn
            },
            lensMarksAreNewer: managed && paths.contains(KeepJudge.lensPath)
                && deletedLensMarksAreNewer(),
            rules: rules,
            page: profiles.currentName,
            profileIsNewer: managed && stored == nil
                && liveProfileIsNewer(),
            sidecarIsNewer: managed && guiConfigWriteLatch() != nil,
            liveSettings: tiler.settings,
            liveSpaces: Set(state.workspaces.allSpaces.map(\.id)),
            liveOwn: KeepFamily.own(in: self),
            storedOwn: storedOwn,
            owesAppWide: owesAppWide
        )
    }
}
