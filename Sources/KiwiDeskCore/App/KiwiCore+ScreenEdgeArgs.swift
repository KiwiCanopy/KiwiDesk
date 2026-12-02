import Foundation

/// A bar's or the pocket's edge argument resolved per screen
/// (#1948, #3376, #3517).
extension KiwiCore {
    /// `screenField`'s arguments — a bar's `edge` (#1948), the
    /// shelf's `pocket_edge` (#3376) — once per key the optional
    /// screen names through the one `areaKeys(named:)` (#3517
    /// rulings 7, 16, 22), the edge checked first so a bad edge
    /// answers as one. Other fields, and a call with no screen,
    /// pass through once. A screen named by number or name while
    /// none is known holds the call for `replay` (#3640).
    func screenResolvedEdgeArgs(
        field: String,
        screenField: String,
        _ args: [JSONValue],
        replay: @escaping @MainActor () -> CommandResponse
    ) -> Result<[[JSONValue]], AppBarSettingError> {
        guard field == screenField, args.count > 1 else {
            return .success([args])
        }
        if case .failure(let error) = BarSettingChoice.value(
            args,
            AppBarEdge.self
        ) {
            return .failure(error)
        }
        if holdsNumberedScreenArg(args[1]) {
            holdSettingsCall(split: false, replay: replay)
            return .success([])
        }
        guard let keys = areaKeys(named: args[1]), !keys.isEmpty else {
            return .failure(
                AppBarSettingError(stringLiteral: Self.unknownScreen)
            )
        }
        return .success(keys.map { Self.args(args, screen: $0) })
    }

    /// The refusal of a screen argument that names no screen.
    static let unknownScreen =
        "expected a screen number, fingerprint or name"

    /// Whether `raw` is shaped like a `Display.fingerprint`: a
    /// name, then a positive `WxH`.
    static func isFingerprint(_ raw: String) -> Bool {
        let parts = Display.fingerprintParts(raw)
        let size = parts.size.split(separator: "x")
        return !parts.name.isEmpty && size.count == 2
            && size.allSatisfy { (Int($0) ?? 0) > 0 }
    }
}
