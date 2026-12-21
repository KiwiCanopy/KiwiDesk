import Foundation

/// `gesture.bind(input, keys, action, layer)` and
/// `gesture.unbind(input, keys, layer)` (#3199): they write the
/// running BASE of `layer`, `default` when it is left out (#3535),
/// so a profile's own override still wins, and last until the next
/// config load. No window moves.
extension KiwiCore {
    func gestureCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let raw = args.first?.stringValue else {
            return .fail("expected a gesture")
        }
        guard let input = GestureInput(rawValue: raw) else {
            return .expected(GestureInput.self)
        }
        let spelling = args.dropFirst().first?.stringValue ?? ""
        guard let keys = ScrollChord(spelling: spelling) else {
            return .fail(
                "expected keys like \"control+option\" or \"hyper\", "
                    + "or \"\""
            )
        }
        let key = GestureKey(input, keys)
        let layerIndex = command == "gesture.bind" ? 3 : 2
        let layer: String
        if args.count > layerIndex {
            guard let name = args[layerIndex].stringValue, !name.isEmpty
            else { return .fail("expected a layer name") }
            layer = name
        } else {
            layer = KeyLayer.defaultName
        }
        var all = mouse.gestures.base
        var base = all[layer]
        switch command {
        case "gesture.unbind":
            base[key] = .unbound
        case "gesture.bind":
            guard let action = Self.gestureAction(args.dropFirst(2).first)
            else {
                return .fail(
                    "expected a family, \"move\" or \"resize\", Lua, "
                        + "or a table of directions"
                )
            }
            if let refusal = action.refusal(on: key) {
                return .fail(Self.gestureRefusal(refusal, key))
            }
            if let refusal = GestureSeeds.shadowRefusal(
                of: key,
                base: base,
                profile: mouse.gestures.profileOverride?.maps[layer],
                shortcutBase: mouse.gestures.shortcutBase,
                layer: layer
            ) {
                return .fail(Self.gestureRefusal(refusal, key))
            }
            base[key] = .bound(action)
        default:
            return .fail("unknown command: \(command)")
        }
        all[layer] = base
        applyGestures(
            base: all,
            profile: mouse.gestures.profileOverride,
            scrollProfile: mouse.scroll.profileOverride
        )
        return .ok()
    }

    /// An action argument: a family or grab name, Lua, or a table
    /// (a split) whose direction keys take Lua and whose axis keys,
    /// `left_right` and `up_down`, take a family (#1873).
    /// Folded through the one `split(normalizing:)`.
    static func gestureAction(_ arg: JSONValue?) -> GestureAction? {
        let table = arg?.objectValue
        if table == nil, let text = arg?.stringValue {
            if let family = GestureFamily(rawValue: text) {
                return .family(family)
            }
            if let grab = ModifierDragAction(rawValue: text) {
                return .grab(grab)
            }
            return text.isEmpty ? nil : .run(LuaAction(lua: text))
        }
        guard let table else { return nil }
        var split = GestureSplit(axes: [:], arms: [:])
        for (name, value) in table {
            guard let text = value.stringValue, !text.isEmpty else {
                return nil
            }
            if let axis = GestureAxis(rawValue: name) {
                guard let family = GestureFamily(rawValue: text) else {
                    return nil
                }
                split.axes[axis] = family
            } else if let direction = GestureDirection(rawValue: name) {
                split.arms[direction] = LuaAction(lua: text)
            } else {
                return nil
            }
        }
        return .split(normalizing: split)
    }

    /// A refusal in CLI English.
    static func gestureRefusal(
        _ refusal: GestureRefusal,
        _ key: GestureKey
    ) -> String {
        let input = key.input.rawValue
        switch refusal {
        case .emptyAction: return "expected an action"
        case .needsModifier: return "\(input) needs a modifier"
        case .singleModifierScroll:
            return "a scroll needs two or more modifiers, or hyper"
        case .shiftOnWheel:
            return "a wheel cannot use shift: macOS makes it sideways"
        case .familyNotOffered:
            return "\(input) takes "
                + key.input.families.map(\.rawValue).joined(separator: ", ")
        case .grabOnlyOnDrag:
            return "only drag and hover_move take move or resize, "
                + "and they take nothing else"
        case .directionalNeedsFamily:
            return "\(input) takes a family or a table of directions"
        case .noDirections:
            return "\(input) has no such direction"
        case .axisNotOffered:
            return "only a swipe takes a family per axis"
        case .keysHeldByDrag:
            return "a click or hover_move cannot share a drag's keys"
        }
    }
}
