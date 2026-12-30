import Foundation

/// `kiwivision.rename_lens(old, new)` (#4362): the one lens verb that
/// writes `gui.json`, since the shortcuts and "Applies to" marks it
/// takes along live in files. It stores the name alone: another
/// session edit of the lens stays unsaved.
extension KiwiCore {
    func renameLens(_ args: [JSONValue]) -> CommandResponse {
        guard isGuiManaged else {
            return .fail("init.lua owns the settings; edit it instead")
        }
        guard let typed = args.first?.stringValue, args.count > 1,
            let raw = args[1].stringValue
        else { return .fail("expected a lens name and a new name") }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        let stored = kiwiVisionStoredLenses.map(\.name)
        guard
            let old = stored.first(where: {
                AppWideSettings.sameLens($0, typed)
            })
        else { return .fail("no saved lens named \(typed)") }
        let new = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let others = (stored + appWide.visionLenses.map(\.name)).filter {
            !AppWideSettings.sameLens($0, old)
        }
        switch LensNameRefusal.of(new, among: others) {
        case .empty: return .fail("expected a new name")
        case .tooLong:
            return .fail(
                "a lens name has at most \(AppWideSettings.lensNameLimit) "
                    + "characters"
            )
        case .taken(let holder):
            return .fail("a lens named \(holder) already exists")
        case nil: break
        }
        guard new != old else { return .ok() }
        do { try refuseNewerFiles() } catch {
            return .fail("nothing was renamed: \(error)")
        }
        guard var snapshot = ruleReachSnapshot() else {
            return .fail("gui.json does not read; nothing was renamed")
        }
        let before = snapshot
        var failure: (any Error)?
        var isStored = false
        withLensReachHeld {
            do {
                try snapshot.rewriteLensHolders(naming: [old]) {
                    LensLuaArg.renamed(in: $0, [old: new])
                }
                snapshot.renameLenses([old: new])
                if let page = profiles.currentName {
                    let layers = snapshot.storedKeyLayers(for: page)
                    snapshot.encodeKeys(
                        KeyPageDraft(
                            profile: page,
                            isLoaded: true,
                            layers: layers,
                            opened: layers,
                            renames: .none
                        )
                    )
                }
                try saveRuleReach(snapshot, origin: .outside)
                isStored = setAppWide(
                    persisting: true,
                    renamingLens: (from: old, to: new)
                ) { settings in
                    settings.visionLenses = settings.visionLenses.map {
                        var lens = $0
                        if AppWideSettings.sameLens(lens.name, old) {
                            lens.name = new
                        }
                        return lens
                    }
                }
            } catch {
                failure = error
            }
        }
        if let failure { return .fail("lens not renamed: \(failure)") }
        // The rule write told Settings ahead of the lens write.
        onRulesKept()
        guard isStored else {
            return .fail(
                "its shortcuts and profiles name \(new) now, but gui.json "
                    + "did not take the lens's own name"
            )
        }
        return Self.renamed(
            reaching: Self.profilesReached(by: snapshot, from: before)
        )
    }
}
