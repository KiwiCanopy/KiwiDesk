import Foundation

/// KiwiHub's sides as the user keeps them, and the one door every
/// opener takes (#4166).
extension KiwiCore {
    /// The sides that are on, in order: what a reader of KiwiHub's
    /// sides asks, never `KiwiHubSide.allCases`
    /// (`KiwiHubSideReaderTests`).
    public var kiwiHubSides: [KiwiHubSide] {
        appWide.kiwiHubSides.shown(clipboardOn: isClipboardOn)
    }

    /// The clipboard history's own switch moved its side: the
    /// shortcuts of an off side go back to macOS (#4167).
    func kiwiHubSidesChanged() {
        keys.setKiwiHubSides(on: kiwiHubSides)
        onAppWideChange()
    }

    /// Whether `lua` opens a side that is off, so its chord is not
    /// KiwiDesk's now and nothing prints it.
    public func opensOffKiwiHubSide(_ lua: String) -> Bool {
        KiwiHubSide(openedBy: lua).map { !kiwiHubSides.contains($0) }
            ?? false
    }

    /// Opens KiwiHub on `side`, switches it there, or closes it
    /// where that side is up; refused where the side is off.
    @discardableResult
    public func showKiwiHub(_ side: KiwiHubSide) -> CommandResponse {
        // Ahead of the refusal: the swipe ends the overview also where
        // the side is off (#4528).
        if side == .spaces, mouse.gestures.isRunningLua,
            mouse.gestures.closeSpaceOverview()
        {
            return .ok()
        }
        if let refusal = offRefusal(side) { return refusal }
        uiBridge.onKiwihubShow(side)
        return .ok()
    }

    /// The last-app opener (#3135), which draws the Windows side and
    /// is off with it.
    func showKiwiHubLastApp() -> CommandResponse {
        if let refusal = offRefusal(.windows) { return refusal }
        uiBridge.onKiwihubShowLastApp()
        return .ok()
    }

    private func offRefusal(_ side: KiwiHubSide) -> CommandResponse? {
        guard !kiwiHubSides.contains(side) else { return nil }
        guard side != .clipboard else { return Self.clipboardSwitch }
        return .fail(
            "the \(side.rawValue) side is off in KiwiHub; "
                + "kiwihub.set_side turns it on"
        )
    }

    /// The history's on/off is this Mac's own, and turning it off
    /// deletes: no verb of the sides moves it (#4167).
    private static let clipboardSwitch = CommandResponse.fail(
        "the clipboard side is the clipboard history; "
            + "clipboard.switch_history or Settings, on the KiwiHub "
            + "page, turns it on or off"
    )

    /// `kiwihub.set_side(side, enabled)`.
    func setKiwiHubSide(_ args: [JSONValue]) -> CommandResponse {
        let raw = args.first?.stringValue
        guard let side = raw.flatMap(KiwiHubSide.init(named:))
        else { return KiwiHubSide.refusal(of: raw) }
        guard let on = args.dropFirst().first?.boolValue else {
            return .fail("expected boolean")
        }
        guard side != .clipboard else { return Self.clipboardSwitch }
        var sides = appWide.kiwiHubSides
        guard sides.set(side, on: on) else {
            return .fail("KiwiHub needs at least one side")
        }
        setAppWide(persisting: false) { $0.kiwiHubSides = sides }
        return .ok()
    }

    /// `kiwihub.set_side_order(sides)`: one list, or one argument
    /// per side. The sides left out follow in the default order, so
    /// none at all restores it.
    func setKiwiHubSideOrder(_ args: [JSONValue]) -> CommandResponse {
        let items: [JSONValue]
        if args.count == 1, let list = args.first?.arrayValue {
            items = list
        } else {
            items = args
        }
        let named = items.compactMap(\.stringValue)
            .compactMap(KiwiHubSide.init(named:))
        guard named.count == items.count else {
            let unread = items.first {
                $0.stringValue.flatMap(KiwiHubSide.init(named:)) == nil
            }
            return KiwiHubSide.refusal(of: unread?.stringValue)
        }
        guard Set(named.map(\.rawValue)).count == named.count else {
            return .fail("expected each side once")
        }
        setAppWide(persisting: false) { $0.kiwiHubSides.reorder(named) }
        return .ok()
    }
}
