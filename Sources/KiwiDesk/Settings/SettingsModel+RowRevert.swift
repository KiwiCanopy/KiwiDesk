import KiwiDeskCore

/// Per-row revert in the draft diff rows (#792): a row's ↺ takes
/// its one change back to the baseline, through the census key's
/// writer or the row's own way back (`SettingsRowRevert`).
extension SettingsModel {
    /// Whether `row` has a way back for its ↺.
    func canRevert(_ row: SettingsDiffRow) -> Bool {
        switch row.revert {
        case .census: SettingsRevertRegister.writers[row.key] != nil
        case .lua, .look, .lookChanges, .ruleReach, .binding,
            .layerMembers, .lensFields, .lensReach, .screenNumbers:
            true
        case .layer(let stored, let page):
            !layerRevertBlocked(stored: stored, page: page)
        case .lens(let stored, let page):
            !lensRevertBlocked(stored: stored, page: page)
        case .spaceName(let stored, _):
            !spaceNameRevertBlocked(stored: stored)
        case .live: target == .live && !row.keepIDs.isEmpty
        case .none, .unstated: false
        }
    }

    /// Whether `row`'s ↺ takes more than its own row — a whole
    /// layer or lens, every shortcut change, or a gap group's numbers
    /// listed beside its choice — and so asks first.
    func revertTakesGroup(_ row: SettingsDiffRow) -> Bool {
        switch row.revert {
        case .census:
            SettingsRevertRegister.writers[row.key]?.takesGroup == true
                || choiceTakesListedRows(row.key)
        case .layer, .lens: true
        default: false
        }
    }

    /// Whether `key` is the choice of a group whose numbers changed
    /// too (#4608). Its writer puts both back, and a choice listed on
    /// its own lists those numbers beside it.
    private func choiceTakesListedRows(_ key: SettingKey) -> Bool {
        guard
            let master = SettingKey.summaryChoices
                .first(where: { $0.value == key })?.key
        else { return false }
        let changed = Set(draftDiff.changedSettings)
        return SettingKey.summaryAxes[master, default: []]
            .contains { !changed.isDisjoint(with: $0) }
    }

    /// Takes `row`'s change back to the baseline.
    func revert(_ row: SettingsDiffRow) {
        revertingUnderOpenSpace {
            revertingUnderOpenRow { takeBack(row) }
        }
    }

    private func takeBack(_ row: SettingsDiffRow) {
        switch row.revert {
        case .census:
            SettingsRevertRegister.writers[row.key]?.apply(
                self,
                row.instance
            )
        case .lua:
            luaSource = cleanLuaSource
        case .screenNumbers:
            revertScreenNumbers()
        case .look(let profile):
            if let stored = lookReachStored[profile] {
                setLookFollows(profile, stored)
            } else {
                lookReachEdits[profile] = nil
            }
        case .lookChanges:
            config.settings = ShelfLook.unpicked(
                config.settings,
                to: diffBaseline.settings
            )
        case .ruleReach(let app):
            revertRuleReach(of: row.key, app: app)
        case .live:
            revertLive(row.keepIDs)
        case .binding(let layer, let lua):
            revertBinding(layer: layer, lua: lua)
        case .layer(let stored, let page):
            revertLayer(stored: stored, page: page)
        case .layerMembers(let page, let profile):
            revertLayerMembers(page: page, profile: profile)
        case .lens(let stored, let page):
            revertLens(stored: stored, page: page)
        case .lensFields(let page):
            revertLensFields(page: page)
        case .lensReach(let page, let profile):
            revertLensReach(page: page, profile: profile)
        case .spaceName(let stored, let page):
            revertSpaceName(stored: stored, page: page)
        case .none, .unstated:
            break
        }
    }

    /// One app's rule back to the baseline, with the reach the
    /// draft gave it (#1393): a reach row reports the rule's effect
    /// on another profile, so its way back is the rule's.
    private func revertRuleReach(of key: SettingKey, app: String) {
        switch key {
        case .appRules(.appRules):
            SettingsRevertRegister.revertSubject(self, .space, app)
        case .appRules(.titledAppRules):
            SettingsRevertRegister.revertSubject(self, .titledSpace, app)
        case .appRules(.floatRules):
            SettingsRevertRegister.revertSubject(self, .float, app)
        case .shortcuts(.layers):
            // A shortcut's reach row: the binding and its reach. A key
            // sequence's reach row draws no ↺ (#3124).
            guard !RuleReachTable<String>.isSequenceKey(app) else { break }
            let parts = RuleReachTable<String>.keyParts(app)
            revertBinding(layer: parts.layer, lua: parts.lua)
        case .shortcuts(.gestureBindings):
            SettingsRevertRegister.revertSubject(self, .gesture, app)
        case .appRules(.tileRules):
            SettingsRevertRegister.revertSubject(self, .tile, app)
        // One value a profile holds: the key's writer takes it back
        // with its reach (#4381).
        case .appRules(.floatAutomatically):
            SettingsRevertRegister.writers[key]?.apply(self, nil)
        case .behaviour(.tilingStart), .behaviour(.tilingOffHidesBorders),
            .behaviour(.tilingOffHidesBars),
            .shortcuts(.spaceHistory), .shortcuts(.focusWrap),
            .shortcuts(.modeCycle), .shortcuts(.scrollLongSwipes),
            .shortcuts(.scrollNaturalTrackpad),
            .shortcuts(.scrollNaturalMouse):
            SettingsRevertRegister.writers[key]?.apply(self, nil)
        default:
            // A dead ↺: `canRevert` offers one on every reach row.
            assertionFailure("no reach revert for \(key)")
        }
    }
}
