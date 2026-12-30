import Foundation

/// Where the scroll gestures' settings reach the tap (#1656).
extension KiwiCore {
    /// The ONE resolve: the base with the live profile's override
    /// on top, sanitised, handed to the tap through the front's one
    /// door. A config load passes the base it read; a profile
    /// apply passes nil and keeps the base in hand, which under a
    /// Lua-owned config is what `init.lua`'s verbs declared.
    func applyScrollGestures(
        base: ScrollGestureBase? = nil,
        profile: ScrollGestureOverride?
    ) {
        let gestures = mouse.scroll
        let base = base ?? gestures.base
        let raw = profile?.resolved(onto: base) ?? base
        let resolved = raw.sanitized
        // Said once per change, not on every re-resolve.
        if resolved != raw, resolved != gestures.resolved {
            onLog("scroll_gesture: refused values turned off or clamped")
        }
        let bindings = mouse.gestures.resolved
        gestures.adoptResolution(
            base: base,
            profileOverride: profile,
            resolved: resolved,
            routes: Self.scrollRoutes(bindings)
        )
        mouse.trackpad.resolve(
            bindings,
            natural: gestures.settings.naturalTrackpad
        )
    }

    /// A config load's reset: the load configures at its tail.
    func resetScrollGestureInputs() {
        mouse.scroll.resetInputs()
    }

    /// `scroll_gesture.*`: the live profile's value or the base,
    /// until the files are next applied (#4424). No window moves, so
    /// no retile.
    func scrollGestureCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "scroll_gesture.set_natural_scrolling":
            return withReach(command, args, writeNaturalScrolling)
        case "scroll_gesture.set_long_swipes":
            return withReach(command, args) { args, reach in
                guard let enabled = args.first?.boolValue else {
                    return .refused(.fail("expected boolean"))
                }
                let held = mouse.scroll.profileOverride?.longSwipes != nil
                writeScrollGesture(
                    reach,
                    own: { $0.longSwipes = enabled },
                    base: { $0.longSwipes = enabled }
                )
                return .wrote(held: held)
            }
        case "scroll_gesture.set_step_length":
            return setStepLength(args)
        default:
            return .fail("unknown command: \(command)")
        }
    }

    private func writeNaturalScrolling(
        _ args: [JSONValue],
        _ reach: SettingReach
    ) -> ReachWrite {
        guard let value = Self.naturalScrolling(args.first) else {
            return .refused(.fail("expected boolean or \"system\""))
        }
        var inputs = ScrollInput.allCases
        if let raw = args.dropFirst().first, raw != .null {
            guard let input = raw.stringValue.flatMap(ScrollInput.init)
            else { return .refused(.expected(ScrollInput.self)) }
            inputs = [input]
        }
        let own = mouse.scroll.profileOverride
        let held = inputs.allSatisfy { input in
            switch input {
            case .trackpad: own?.naturalTrackpad != nil
            case .mouse: own?.naturalMouse != nil
            }
        }
        for input in inputs {
            switch input {
            case .trackpad:
                writeScrollGesture(
                    reach,
                    own: { $0.naturalTrackpad = value },
                    base: { $0.naturalTrackpad = value }
                )
            case .mouse:
                writeScrollGesture(
                    reach,
                    own: { $0.naturalMouse = value },
                    base: { $0.naturalMouse = value }
                )
            }
        }
        return .wrote(held: held)
    }

    /// The one field with no value per profile.
    private func setStepLength(_ args: [JSONValue]) -> CommandResponse {
        let range = ScrollGestureBase.stepLengthRange
        guard let length = args.first?.numberValue, range.contains(length)
        else {
            return .fail(
                "expected mm from \(Int(range.lowerBound)) "
                    + "to \(Int(range.upperBound))"
            )
        }
        writeScrollGesture(
            .shared,
            own: { _ in },
            base: { $0.stepLength = length }
        )
        return reachAnswer(.shared)
    }

    private func writeScrollGesture(
        _ reach: SettingReach,
        own: (inout ScrollGestureOverride) -> Void,
        base: (inout ScrollGestureBase) -> Void
    ) {
        var shared = mouse.scroll.base
        var profile = mouse.scroll.profileOverride
        switch reach {
        case .profile:
            var value = profile ?? ScrollGestureOverride()
            own(&value)
            profile = value
        case .shared: base(&shared)
        }
        applyScrollGestures(base: shared, profile: profile)
    }

    /// A Natural scrolling argument: a boolean pins it, `"system"`
    /// follows macOS (#3200).
    static func naturalScrolling(_ arg: JSONValue?) -> NaturalScrolling? {
        if let flag = arg?.boolValue { return .pinned(flag) }
        return arg?.stringValue == NaturalScrolling.systemSpelling
            ? .system : nil
    }
}
