import Foundation

/// The `look_change` event (#3924). Every door that paints the desk
/// writes `tiler.settings`, so one settle there announces them all;
/// no setter or wear door emits by itself.
extension KiwiCore {
    /// How long the settings must hold still before the look is
    /// announced. Outlasts the gap between two CLI calls (about
    /// 22 ms measured), so a script painting setter by setter sends
    /// one event.
    static let lookSettleDelay = Duration.milliseconds(250)

    /// Bootstrap-time: the one wiring of the trigger.
    func wireLookChange() {
        tiler.onSettingsMoved = { [weak self] in
            self?.scheduleLookSettle()
        }
    }

    /// Restarts the settle. No `maxWait`: a cap would announce a
    /// half-applied theme.
    func scheduleLookSettle() {
        deferred.schedule(.lookSettle, after: Self.lookSettleDelay) {
            [weak self] in
            self?.settleLook()
        }
    }

    /// Fires `look_change` where the paint differs from the one last
    /// announced. The library is read only then.
    func settleLook() {
        let body = LookBody(of: tiler.settings)
        if let last = announcedLook, last.paintsAlike(body) { return }
        announcedLook = body
        emitLookChange(body)
    }

    /// The four fields `look_change` and `look.current` share:
    /// `body`'s paint and the library look the desk wears.
    func lookPayload(_ body: LookBody) -> [String: JSONValue] {
        let named = namedLook()
        return [
            "name": named.map { .string($0.look.name) } ?? .null,
            "worn": named?.match.wireName.map { .string($0) } ?? .null,
            "style": .object(body.style),
            "colors": .object(body.colors.mapValues { .string($0) }),
        ]
    }

    /// The library look worn and how far: `wornLibraryLook`, else
    /// the first worn in other colours, as `look.list` orders.
    private func namedLook() -> (look: ShelfLook, match: LookMatch)? {
        if let look = wornLibraryLook { return (look, .applied) }
        let settings = tiler.settings
        return (bundledLooks + userLooks)
            .first { $0.match(settings) == .otherColors }
            .map { ($0, .otherColors) }
    }

    private func emitLookChange(_ body: LookBody) {
        let data = lookPayload(body)
        bus.emit(
            .lookChange,
            data: .object(data),
            luaArgs: ["name", "worn", "colors", "style"].map {
                data[$0]?.luaValue ?? .none
            }
        )
    }
}

extension LookMatch {
    /// How `look.list`, `look.current` and `look_change` spell a
    /// match; nil for none.
    var wireName: String? {
        switch self {
        case .applied: return "applied"
        case .otherColors: return "other_colors"
        case .none: return nil
        }
    }
}

extension LookBody {
    /// Whether `other` draws the same: equal styling, and colours
    /// equal as parsed, so a respelled hex is no change. Origin and
    /// wallpaper are no paint.
    func paintsAlike(_ other: LookBody) -> Bool {
        style == other.style
            && colors.count == other.colors.count
            && colors.allSatisfy { path, hex in
                other.colors[path].map {
                    ColorPalette.sameColor(hex, $0)
                } ?? false
            }
    }
}
