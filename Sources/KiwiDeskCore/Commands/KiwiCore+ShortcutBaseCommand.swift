import Foundation

/// `set_shortcut_base(base)` (#4363 ▸ Ruling): the "Shortcuts use"
/// switch and its Save in one, over the live profile's page.
extension KiwiCore {
    nonisolated static let setShortcutBaseCommand = "set_shortcut_base"

    func setShortcutBase(_ args: [JSONValue]) -> CommandResponse {
        guard let base = args.first?.stringValue.flatMap(ShortcutBase.init)
        else { return .expected(ShortcutBase.self) }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        do { try refuseNewerFiles() } catch {
            return .fail("shortcuts not saved: \(error)")
        }
        guard let (stored, name) = shortcutPage() else {
            return Self.noShortcutPage
        }
        // The switch rewrites every gesture, so one nobody saved would
        // be saved with it.
        guard
            !unkeptPaths(stored, name).contains(where: {
                $0.prefix(2).contains(KeepRoot.gesture)
            })
        else {
            return .fail(
                "a gesture has an unsaved change; keep or revert it first"
            )
        }
        let opened = storedPage(stored, name)
        var page = opened
        ShortcutBaseSwitch.apply(
            base,
            to: &page,
            holding: stored.sharedChords(hiddenFrom: opened)
        )
        var snapshot = stored
        if base != opened.shortcutBase {
            do {
                try snapshot.moveBases(with: page, for: name)
                snapshot.encode(page, opened: opened, for: name)
                try saveMovedBase(snapshot, for: name)
            } catch {
                return .fail("shortcuts not saved: \(error)")
            }
        }
        let was = Dictionary(
            opened.layers.flatMap(\.bindings).map { ($0.id, $0.combo) }
        ) { first, _ in first }
        return .ok(
            .object([
                "base": .string(base.rawValue),
                "moved": .number(
                    Double(
                        page.layers.flatMap(\.bindings).filter {
                            was[$0.id] != $0.combo
                        }.count
                    )
                ),
                "left": .array(
                    Self.keysLeft(by: page, name, in: snapshot)
                        + Self.gesturesLeft(by: page, name, in: snapshot)
                ),
                "rule_profiles": .array(
                    Self.profilesReached(by: snapshot, from: stored)
                        .map(JSONValue.string)
                ),
            ])
        )
    }

    /// What the running values hold and the files do not, over every
    /// setting a profile may own: a verb that writes from the files
    /// would lose it, or save it with its own change. An own value the
    /// files match by following is none: `KeepJudge.holds` calls it
    /// stored, so no keep could clear it.
    func unkeptPaths(_ stored: RuleReachSnapshot, _ page: String)
        -> [[String]]
    {
        let live = JSONValue.object(KeepFamily.document { $0.live(self) })
        let files = JSONValue.object(
            KeepFamily.document { $0.stored(stored, page) }
        )
        return KeepFamily.diff(live, files)
    }

    /// `name`'s shortcuts and gestures as the files resolve them.
    private func storedPage(_ stored: RuleReachSnapshot, _ name: String)
        -> GuiConfig
    {
        var page = GuiConfig()
        page.spaces = capturedSpaces.map(\.id)
        page.shortcutBase = stored.gestureShortcutBase
        page.layers = stored.storedKeyLayers(for: name)
        page.gesture = stored.storedGestureBase.overlaid(
            by: stored.gestures.gestureOverride(for: name)
        )
        return page
    }

    /// Saves `snapshot` with its gestures live.
    private func saveMovedBase(
        _ snapshot: RuleReachSnapshot,
        for name: String
    ) throws {
        try withLiveGestures(
            Self.sharedGestures(of: snapshot),
            on: snapshot.gestureShortcutBase,
            own: snapshot.gestures.gestureOverride(for: name)
        ) {
            try saveRuleReach(snapshot, origin: .outside)
        }
    }

    static func sharedGestures(of snapshot: RuleReachSnapshot)
        -> LayerGestures
    {
        snapshot.gestures.gestureBase(
            original: snapshot.storedGestureBase,
            shortcutBase: snapshot.gestureShortcutBase
        )
    }

    /// Runs `save` with these gestures live, since registering the keys
    /// resolves the running layer's; a save that fails puts the old ones
    /// back. A nil `base` leaves the one in use.
    func withLiveGestures(
        _ shared: LayerGestures,
        on base: ShortcutBase? = nil,
        own: LayerGestures?,
        _ save: () throws -> Void
    ) throws {
        let gestures = mouse.gestures
        let was = (
            shared: gestures.base, base: gestures.shortcutBase,
            own: gestures.profileOverride
        )
        let scroll = mouse.scroll.profileOverride
        applyGestures(
            base: shared,
            shortcutBase: base,
            profile: own,
            scrollProfile: scroll
        )
        do { try save() } catch {
            applyGestures(
                base: was.shared,
                shortcutBase: was.base,
                profile: was.own,
                scrollProfile: scroll
            )
            throw error
        }
    }
}
