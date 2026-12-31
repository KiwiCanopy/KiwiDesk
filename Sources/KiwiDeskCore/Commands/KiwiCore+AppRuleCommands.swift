import Foundation

/// The `app_rule.*` verbs (#1685 ▸ Ruling 6c): read and change the
/// live app→Space, float and tile rules from Lua, the CLI and
/// `kiwidesk mcp`. A change is live only — `keep_settings` or a
/// Settings Save stores it — and a config reload, a profile apply
/// or a rule Save re-resolves it from the files.
extension KiwiCore {
    func appRuleCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "app_rule.list":
            return .ok(appRuleList())
        case "app_rule.set_space":
            guard let app = ruleApp(args) else { return noApp }
            guard let raw = args.dropFirst().first?.stringValue,
                !raw.isEmpty
            else {
                return .fail("expected space id")
            }
            guard state.workspaces[SpaceID(raw)] != nil else {
                return .fail("unknown space: \(raw)")
            }
            if let title = ruleTitle(args, at: 2) {
                setLiveTitledRule(app, title, SpaceID(raw))
            } else {
                state.appRules[app] = SpaceID(raw)
            }
            return .ok()
        case "app_rule.remove_space":
            guard let app = ruleApp(args) else { return noApp }
            if let title = ruleTitle(args, at: 1) {
                let rule = AppTitleRule.rule(app: app, title: title)
                guard state.titledAppRules.rawRules[rule] != nil else {
                    return .fail("no app rule for \(rule)")
                }
                setLiveTitledRule(app, title, nil)
                return .ok()
            }
            guard state.appRules[app] != nil else {
                return .fail("no app rule for \(app)")
            }
            state.appRules[app] = nil
            return .ok()
        case "app_rule.set_float":
            guard let rule = floatRule(args) else { return noApp }
            let live = eventLoop.floatRules.rawRules
            guard !live.contains(rule) else { return .ok() }
            setLiveFloatRules(live + [rule])
            return .ok()
        case "app_rule.remove_float":
            guard let rule = floatRule(args) else { return noApp }
            let live = eventLoop.floatRules.rawRules
            guard live.contains(rule) else {
                return .fail("no float rule \(rule)")
            }
            setLiveFloatRules(live.filter { $0 != rule })
            return .ok()
        case "app_rule.set_tile":
            guard let app = tileApp(args) else { return noApp }
            let live = eventLoop.floatRules.guess.tileRules
            guard !live.contains(app) else { return .ok() }
            setLiveTileRules(live + [app])
            return .ok()
        case "app_rule.remove_tile":
            guard let app = tileApp(args) else { return noApp }
            let live = eventLoop.floatRules.guess.tileRules
            guard live.contains(app) else {
                return .fail("no tile rule for \(app)")
            }
            setLiveTileRules(live.filter { $0 != app })
            return .ok()
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// The live rules as the resolver left them, and who owns the
    /// base they resolve over.
    private func appRuleList() -> JSONValue {
        let floats = eventLoop.floatRules
        return .object([
            "app_rules": .object(state.appRules.mapValues { .string($0.raw) }),
            "titled_app_rules": .object(
                state.titledAppRules.rawRules.mapValues { .string($0.raw) }
            ),
            "float_rules": .array(
                floats.rawRules.sorted().map(JSONValue.string)
            ),
            "tile_rules": .array(
                floats.guess.tileRules.sorted().map(JSONValue.string)
            ),
            "ignore_rules": .array(
                eventLoop.ignoreRules.rawRules.sorted().map(JSONValue.string)
            ),
            "float_automatically": .bool(floats.guess.enabled),
            "owner": .string(isGuiManaged ? "gui" : "lua"),
            "profile": profiles.currentName.map { .string($0) } ?? .null,
        ])
    }

    /// One app's live rules, the slice `app_rule.list` holds for
    /// it: `explain_window` and `explain_app` both read this. `app`
    /// is its rule key, `AppRef.listKey` (#3211).
    func appRuleFacts(_ app: String?) -> JSONValue {
        guard let app = app?.lowercased() else { return .null }
        let floats = eventLoop.floatRules
        let mine = floats.rules(of: app)
        return .object([
            "space": state.appRules[app].map { .string($0.raw) }
                ?? .null,
            "titled_app_rules": .object(
                Dictionary(
                    uniqueKeysWithValues: state.titledAppRules
                        .order(of: app).map { ($0.key, .string($0.space.raw)) }
                )
            ),
            "float_rules": .array(mine.sorted().map(JSONValue.string)),
            "tile_rule": .bool(floats.guess.tileRules.contains(app)),
            "float_automatically": .bool(floats.guess.enabled),
        ])
    }

    /// Installs `rules` live over the current guess, and re-checks
    /// open windows where this call site may (`setFloatAutomatically`
    /// is the precedent).
    private func setLiveFloatRules(_ rules: [String]) {
        let live = eventLoop.floatRules
        installFloatRules(FloatRules(rules, guess: live.guess))
        if mayReconcileWindowRulesNow { eventLoop.reconcileAll() }
    }

    /// `setLiveFloatRules` for the Tile rules (#4363).
    private func setLiveTileRules(_ rules: [String]) {
        let live = eventLoop.floatRules
        installFloatRules(
            FloatRules(
                live.rawRules,
                guess: FloatGuess(
                    enabled: live.guess.enabled,
                    tileRules: rules
                )
            )
        )
        if mayReconcileWindowRulesNow { eventLoop.reconcileAll() }
    }

    /// A Tile rule's app; nil beside a title, which it cannot take.
    private func tileApp(_ args: [JSONValue]) -> String? {
        args.count == 1 ? ruleApp(args) : nil
    }

    /// The first argument as a lowercased rule key — a bundle id,
    /// or a process name where the app has none (#3211); nil when
    /// empty or when it carries a title, which only a float rule
    /// takes. The KiwiHub window rules read it too (#4526).
    func ruleApp(_ args: [JSONValue]) -> String? {
        let app = args.first?.stringValue?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard let app, !app.isEmpty, !app.contains(":") else {
            return nil
        }
        return app
    }

    /// The non-empty title argument at `index`, nil where absent.
    func ruleTitle(_ args: [JSONValue], at index: Int) -> String? {
        guard args.count > index, let title = args[index].stringValue,
            !title.isEmpty
        else { return nil }
        return title
    }

    /// Sets `app`'s titled Space rule for `title` live, or removes
    /// it for a nil `space` (#3341).
    private func setLiveTitledRule(
        _ app: String,
        _ title: String,
        _ space: SpaceID?
    ) {
        var rules = state.titledAppRules.rawRules
        rules[AppTitleRule.rule(app: app, title: title)] = space
        state.titledAppRules = TitledSpaceRules(rules)
    }

    /// `app` or `app:title`, normalized as the resolver stores it.
    private func floatRule(_ args: [JSONValue]) -> String? {
        guard let app = ruleApp(args) else { return nil }
        guard let title = args.dropFirst().first?.stringValue,
            !title.isEmpty
        else { return app }
        return AppTitleRule.rule(app: app, title: title)
    }

    var noApp: CommandResponse {
        .fail("expected an app's bundle id or process name")
    }
}
