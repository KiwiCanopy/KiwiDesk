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
        let ownBefore = KeepFamily.own(in: self)
        var response = execute(request.command, args: args)
        let after = keepDocument
        let own = KeepFamily.own(in: self)
        let moved = KeepFamily.diff(before, after)
        // An own value equal to the shared one goes without moving a
        // value; its keep still owes the file (#4363).
        let dropped = ownBefore.subtracting(own).subtracting(moved)
            .sorted { $0.lexicographicallyPrecedes($1) }
        let touched = KeepFamily.withoutFollowers(moved + dropped, own: own)
            .filter { Self.isSettledLeaf($0, before, after) }
        let watched = (request.keepWatch ?? []).compactMap(
            KeepPointer.path(_:)
        )
        let judge =
            touched.isEmpty && watched.isEmpty
            ? nil
            : keepJudge(
                live: after,
                judgingRules: (touched + watched).contains(
                    where: Self.isRulePath
                )
            )
        response.changes = ChangeReport(
            profile: profiles.currentName,
            touched: touched.filter {
                !dropped.contains($0) || judge?.owesDrop($0) == true
            }.compactMap { judge?.verdict(of: $0) },
            watched: watched.compactMap { judge?.verdict(of: $0) }
        )
        return response
    }

    /// The live values a keep can name: the settings as their file
    /// stores them, each live Space's layout, and the app-wide
    /// values by their `gui.json` groups, of which a keep writes the
    /// tiling toggle's alone, and what a profile may own
    /// (`KeepFamily`). `get_settings` (#2782) reads it back too.
    var keepDocument: JSONValue {
        var modes: [String: JSONValue] = [:]
        for space in state.workspaces.allSpaces {
            modes[space.id.raw] = .string(space.mode.rawValue)
        }
        var document: [String: JSONValue] = [
            KeepRoot.settings: tiler.settings.keepJSON ?? .null,
            KeepRoot.spaceModes: .object(modes),
            KeepRoot.appWide: appWide.groupsJSON,
        ]
        document.merge(KeepFamily.document { $0.live(self) }) { $1 }
        return .object(document)
    }

    /// A Space made or dropped is no change of its layout: a mode
    /// leaf counts only where the Space is on both sides.
    private static func isSettledLeaf(
        _ path: [String],
        _ before: JSONValue,
        _ after: JSONValue
    ) -> Bool {
        guard path.first == KeepRoot.spaceModes else { return true }
        return KeepPointer.value(at: path, in: before) != nil
            && KeepPointer.value(at: path, in: after) != nil
    }

    /// The one reading of both sides a report judges against, taken
    /// once: the stored profile is read only here, and only where a
    /// leaf is to be judged — a caller holding leaves, never the
    /// switch path (profiles-change-report.md ▸ A change report reads one
    /// judgement, beside #1245).
    /// `judgingRules` reads the rule snapshot — every profile and
    /// `gui.json` — only where a rule leaf is judged.
    func keepJudge(
        live: JSONValue? = nil,
        judgingRules: Bool = true
    ) -> KeepJudge {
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
            rules: rules,
            page: profiles.currentName,
            profileIsNewer: managed && stored == nil
                && liveProfileIsNewer(),
            sidecarIsNewer: managed && guiConfigWriteLatch() != nil,
            liveSettings: tiler.settings,
            liveSpaces: Set(state.workspaces.allSpaces.map(\.id)),
            liveOwn: KeepFamily.own(in: self),
            storedOwn: storedOwn,
            droppedOwn: droppedOwnPaths,
            owesAppWide: owesAppWide
        )
    }
}
