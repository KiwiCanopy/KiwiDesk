import Foundation
import KiwiDeskCore

/// Every layer the page gains goes through ONE decider,
/// `layerAdmission`, and is recorded as a membership the layer pass
/// places (#2022), so the page never
/// decides on its own which layers exist where.
extension SettingsModel {
    /// What adding `name` would do; nil for an empty name or one
    /// the page already has.
    func layerAdmission(_ name: String) -> LayerAdmission? {
        guard !name.isEmpty, !pageHasLayer(name) else { return nil }
        if addUndoesDelete(name) { return .rejoin }
        return layeredReach?.layerAdmission(
            name,
            editing: reachProfile,
            isLoaded: reachIsLoaded,
            order: profileMenuOrder
        ) ?? .new
    }

    /// Why renaming the page's layer `old` to `new` is refused, in
    /// words; nil when it may. A rename takes only a name the
    /// decider calls `.new` — never a shared layer's, which Add
    /// joins — and never one a profile the rename reaches holds.
    func layerRenameRefusal(_ old: String, _ new: String) -> String? {
        guard new != old else { return nil }
        if let refusal = layerOnPageRefusal(new) { return refusal }
        switch layerRenameAdmission(old, new) {
        case .new?, nil: return nil
        case .clash(let holder)?: return LayerReachWords.clash(holder, new)
        case .rejoin?: return LayerReachWords.renameOntoShared(new)
        case .sharedElsewhere?: return LayerReachWords.joinOnLoadedPage
        }
    }

    /// What the rename would do, the page's own names aside; nil for
    /// an empty name.
    func layerRenameAdmission(
        _ old: String,
        _ new: String
    ) -> LayerAdmission? {
        guard !new.isEmpty else { return nil }
        return layeredReach?.layerRenameAdmission(
            old,
            new,
            editing: reachProfile,
            isLoaded: reachIsLoaded,
            order: profileMenuOrder
        ) ?? .new
    }

    /// Why `name` is refused because the page already has it; nil
    /// otherwise. Add and Rename both say it (#3263).
    func layerOnPageRefusal(_ name: String) -> String? {
        pageHasLayer(name) ? LayerReachWords.onPage(name) : nil
    }

    /// Whether adding `name` takes back its delete here, which is not
    /// saved yet: the layer returns as the saved page has it, with the
    /// profile's own changes (#4582). After a Save it joins the shared
    /// one.
    private func addUndoesDelete(_ name: String) -> Bool {
        reachEdits.deletedLayers[name] == .here
            && cleanConfig.layers.contains { $0.name == name }
    }

    /// The icon a rejoined shared layer brings, which Add keeps,
    /// empty for none; nil where Add would not rejoin.
    func rejoinedLayerIcon(_ name: String) -> String? {
        guard layerAdmission(name) == .rejoin else { return nil }
        let back =
            addUndoesDelete(name)
            ? cleanConfig.layers.first { $0.name == name }
            : storedSharedLayer(name)
        return back?.icon ?? ""
    }

    /// Whether Add may take `name`.
    func canAddLayer(_ name: String) -> Bool {
        switch layerAdmission(name) {
        case .new?, .rejoin?: true
        case .clash?, .sharedElsewhere?, nil: false
        }
    }

    /// Whether adding `name` puts this profile back in a shared
    /// layer it leaves out, rather than making a new one.
    func layerAddRejoins(_ name: String) -> Bool {
        layerAdmission(name) == .rejoin && storedSharedLayer(name) != nil
    }

    /// Adds `name` to the page and says whether it did. A new layer
    /// takes `icon`; a rejoined shared one keeps its own.
    @discardableResult
    func addLayer(_ name: String, icon: String? = nil) -> Bool {
        switch layerAdmission(name) {
        case .rejoin? where addUndoesDelete(name):
            revertLayer(stored: name, page: nil, chordsStay: true)
            return true
        case .rejoin?:
            guard let shared = storedSharedLayer(name) else { return false }
            config.layers = KeyLayerEdits.insertLayer(
                draftLog.renames.take(
                    shared,
                    onto: config,
                    from: cleanConfig
                ),
                into: config.layers,
                order: layeredReach?.storedKeyBase.map(\.name) ?? []
            )
            recordRejoined(name)
            if reachEdits.deletedLayers[name] != nil {
                takeStoredGestures(of: name)
            }
            return true
        case .new?:
            config.layers.append(
                KeyLayerEdits.newLayer(
                    name,
                    icon: icon,
                    on: config.shortcutBase
                )
            )
            recordCreated(name)
            return true
        case .clash?, .sharedElsewhere?, nil:
            return false
        }
    }

    /// Whether the page already has a layer named `name`.
    private func pageHasLayer(_ name: String) -> Bool {
        config.layers.contains { $0.name == name }
    }

    /// The shared layer by `name` the stored base holds, which a
    /// rejoin brings back as it is.
    private func storedSharedLayer(_ name: String) -> KeyLayer? {
        layeredReach?.storedKeyBase.first { $0.name == name }
    }

    /// Records a new page layer where a new row starts
    /// (`RuleReachSnapshot.newLayerMembers`).
    private func recordCreated(_ name: String) {
        guard let editing = reachProfile, let snapshot = layeredReach
        else { return }
        let members = snapshot.newLayerMembers(
            name,
            editing: editing,
            isLoaded: reachIsLoaded
        )
        reachEdits.layers[name] = LayerEdit(
            stored: nil,
            members: LayerMembers(
                shared: members.shared,
                profiles: members.profiles
            )
        )
    }

    /// Ticks the edited profile back into a shared layer its saved page
    /// has not, whose switch rows stay gone.
    /// Every other holder keeps the layer.
    private func recordRejoined(_ name: String) {
        guard let editing = reachProfile else { return }
        let holders = layerReach(name)?.users ?? []
        reachEdits.layers[name] = LayerEdit(
            stored: name,
            members: LayerMembers(
                shared: true,
                profiles: holders.union([editing])
            )
        )
    }
}
