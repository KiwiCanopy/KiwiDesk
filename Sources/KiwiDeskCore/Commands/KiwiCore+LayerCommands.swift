import Foundation

/// The `layer.*` verbs (#4367 ▸ Ruling): the live profile's keyboard
/// layers, through the edits Settings' Save makes, saved at once.
extension KiwiCore {
    nonisolated static let addLayerCommand = "layer.add"
    nonisolated static let renameLayerCommand = "layer.rename"
    nonisolated static let setLayerIconCommand = "layer.set_icon"
    nonisolated static let deleteLayerCommand = "layer.delete"

    /// Makes a defined layer the running one.
    func switchLayerCommand(_ args: [JSONValue]) -> CommandResponse {
        guard let name = args.first?.stringValue else {
            return .fail("expected a layer's name")
        }
        return keys.switchLayer(name).map { .fail($0) } ?? .ok()
    }

    /// Every arm names itself before the shared refusals, so the
    /// dispatch probe reads an unknown verb as one.
    func layerCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case Self.addLayerCommand:
            return editingLayers(args) { addLayer($0, args, $1, $2) }
        case Self.renameLayerCommand:
            return editingLayers(args) { renameLayer($0, args, $1, $2) }
        case Self.setLayerIconCommand:
            return editingLayers(args) { setLayerIcon($0, args, $1, $2) }
        case Self.deleteLayerCommand:
            return editingLayers(args) { deleteLayer($0, args, $1, $2) }
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// Runs `edit` with the layer named first, the stored files and
    /// the live page. A layer can stand in every profile's file, so one
    /// a newer KiwiDesk wrote refuses the whole edit.
    private func editingLayers(
        _ args: [JSONValue],
        _ edit: (String, RuleReachSnapshot, String) -> CommandResponse
    ) -> CommandResponse {
        guard let name = Self.layerName(args.first) else {
            return .fail("expected a layer's name")
        }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        do { try refuseNewerFiles() } catch {
            return .fail("layers not saved: \(error)")
        }
        guard let (snapshot, page) = shortcutPage() else {
            return .fail(Self.noShortcutPageReason("layer"))
        }
        return edit(name, snapshot, page)
    }

    private static func layerName(_ value: JSONValue?) -> String? {
        let name = value?.stringValue?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.flatMap { $0.isEmpty ? nil : $0 }
    }

    // MARK: - Add

    private func addLayer(
        _ name: String,
        _ args: [JSONValue],
        _ stored: RuleReachSnapshot,
        _ page: String
    ) -> CommandResponse {
        guard let icon = Self.layerIcon(args.dropFirst().first) else {
            return .fail(Self.noIcon)
        }
        let table = stored.layerTable
        guard table.resolved(name, for: page) == nil else {
            return .fail("\(page) already has a layer named \(name)")
        }
        let order = stored.storedKeyLayers(for: page).map(\.name)
        var snapshot = stored
        var rejoined = false
        do {
            switch stored.layerAdmission(
                name,
                editing: page,
                isLoaded: true,
                order: profiles.list()
            ) {
            case .clash(let holder):
                return .fail(Self.layerTaken(name, by: holder))
            case .sharedElsewhere:
                return .fail("\(name) is a shared layer")
            case .new:
                let members = stored.newLayerMembers(
                    name,
                    editing: page,
                    isLoaded: true
                )
                try snapshot.setLayerMembers(
                    KeyLayerEdits.newLayer(
                        name,
                        icon: icon,
                        on: stored.gestureShortcutBase
                    ),
                    shared: members.shared,
                    profiles: members.profiles,
                    order: order + [name]
                )
            case .rejoin:
                guard
                    let shared = stored.storedKeyBase.first(where: {
                        $0.name == name
                    })
                else { return .fail("no shared layer named \(name)") }
                rejoined = true
                let holders = table.profiles.filter {
                    table.resolved(name, for: $0) != nil
                }
                try snapshot.setLayerMembers(
                    shared,
                    shared: true,
                    profiles: Set(holders + [page]),
                    order: stored.storedKeyBase.map(\.name)
                )
            }
            try saveRuleReach(snapshot, origin: .outside)
        } catch {
            return .fail("layers not saved: \(error)")
        }
        return .ok(.object(["rejoined": .bool(rejoined)]))
    }

    // MARK: - Rename

    private func renameLayer(
        _ old: String,
        _ args: [JSONValue],
        _ stored: RuleReachSnapshot,
        _ page: String
    ) -> CommandResponse {
        guard let new = Self.layerName(args.dropFirst().first) else {
            return .fail("expected a new name")
        }
        guard old != KeyLayer.defaultName else {
            return .fail("the default layer keeps its name")
        }
        if let missing = missingLayer(old, in: stored, page) {
            return .fail(missing)
        }
        guard new != old else { return .ok() }
        guard stored.layerTable.resolved(new, for: page) == nil else {
            return .fail(Self.layerTaken(new, by: page))
        }
        switch stored.layerRenameAdmission(
            old,
            new,
            editing: page,
            isLoaded: true,
            order: profiles.list()
        ) {
        case .new: break
        case .clash(let holder):
            return .fail(Self.layerTaken(new, by: holder))
        case .rejoin, .sharedElsewhere:
            return .fail(
                "\(new) is a shared layer \(page) leaves out; "
                    + "layer.add joins it"
            )
        }
        let isRunning = keys.currentLayer == old
        return savingLayers(stored, running: isRunning ? new : nil) {
            try $0.renameLayers([old: new])
        } live: {
            $0.renaming(old, to: new)
        } then: {
            Self.reached($0.layerHolders(new, in: profiles.list()))
        }
    }

    // MARK: - Icon

    private func setLayerIcon(
        _ name: String,
        _ args: [JSONValue],
        _ stored: RuleReachSnapshot,
        _ page: String
    ) -> CommandResponse {
        guard args.count > 1, args[1] != .null,
            let icon = Self.layerIcon(args[1])
        else { return .fail(Self.noIcon) }
        if let missing = missingLayer(name, in: stored, page) {
            return .fail(missing)
        }
        func icons(_ snapshot: RuleReachSnapshot) -> [String: String?] {
            snapshot.keyLayers.profiles.reduce(into: [:]) { icons, profile in
                icons[profile] =
                    snapshot.storedKeyLayers(for: profile)
                    .first { $0.name == name }?.icon
            }
        }
        var snapshot = stored
        let answer = writeShortcuts(&snapshot, page) { draft in
            for at in draft.layers.indices
            where draft.layers[at].name == name {
                draft.layers[at].icon = icon
            }
        }
        guard answer.isSuccess, let now = ruleReachSnapshot() else {
            return answer
        }
        let (before, after) = (icons(stored), icons(now))
        return Self.reached(
            profiles.list().filter { before[$0] != after[$0] }
        )
    }

    // MARK: - Delete

    private func deleteLayer(
        _ name: String,
        _ args: [JSONValue],
        _ stored: RuleReachSnapshot,
        _ page: String
    ) -> CommandResponse {
        var reach = EditReach.profile
        if let value = args.dropFirst().first, value != .null {
            guard let named = value.stringValue.flatMap(EditReach.init)
            else { return .expected(EditReach.self) }
            reach = named
        }
        guard name != KeyLayer.defaultName else {
            return .fail("the default layer cannot be deleted")
        }
        let holders = stored.layerHolders(name, in: profiles.list())
        let isAnywhere =
            !holders.isEmpty || stored.layerTable.base[name] != nil
        if reach == .profile || !isAnywhere,
            let missing = missingLayer(name, in: stored, page)
        {
            return .fail(missing)
        }
        // From its last holder the shared layer goes too, as Settings'
        // delete does, or a later add would bring the old one back.
        let everywhere = reach == .everyProfile || holders == [page]
        return savingLayers(stored) {
            try $0.deleteLayer(name, from: everywhere ? nil : page)
        } live: {
            $0.removing(name)
        } liveBase: {
            everywhere
        } then: {
            let left = $0.layerHolders(name, in: profiles.list())
            return .ok(
                .object(["still_in": .array(left.map(JSONValue.string))])
            )
        }
    }

    // MARK: - Shared

    /// Saves `edit` with the live gesture maps moved the same way
    /// first, since registering the keys resolves the running layer's
    /// gestures; a failed save puts them back. `running` names the
    /// layer the keys come back on, nil for the running one.
    private func savingLayers(
        _ stored: RuleReachSnapshot,
        running: String? = nil,
        _ edit: (inout RuleReachSnapshot) throws -> Void,
        live: (LayerGestures) -> LayerGestures,
        liveBase: () -> Bool = { true },
        then finish: (RuleReachSnapshot) -> CommandResponse
    ) -> CommandResponse {
        let base = mouse.gestures.base
        let own = mouse.gestures.profileOverride
        func applyLive(_ base: LayerGestures, _ own: LayerGestures?) {
            applyGestures(
                base: base,
                profile: own,
                scrollProfile: mouse.scroll.profileOverride
            )
        }
        var snapshot = stored
        do {
            try edit(&snapshot)
            applyLive(liveBase() ? live(base) : base, own.map(live))
            try saveRuleReach(
                snapshot,
                origin: .outside,
                runningLayer: running
            )
        } catch {
            applyLive(base, own)
            return .fail("layers not saved: \(error)")
        }
        return finish(snapshot)
    }

    private static func reached(_ profiles: [String]) -> CommandResponse {
        .ok(.object(["profiles": .array(profiles.map(JSONValue.string))]))
    }

    /// The icon `value` names, `.some(nil)` for none; nil for a value
    /// that is no text. Settings takes any text, so this does too.
    private static func layerIcon(_ value: JSONValue?) -> String?? {
        guard let value, value != .null else { return .some(nil) }
        guard let text = value.stringValue else { return nil }
        return .some(text.isEmpty ? nil : text)
    }

    private static let noIcon =
        "expected an SF Symbol name or a short text, empty for none"

    private static func layerTaken(_ name: String, by holder: String)
        -> String
    {
        "\(holder) already has a layer named \(name)"
    }
}
