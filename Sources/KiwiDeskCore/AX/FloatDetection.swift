import ApplicationServices
import Foundation

/// Classifies windows from AX and CGWindow signals for tiling or floating.
public enum FloatDetection {
    /// Subroles identifying auxiliary windows (dialogs, panels, PIP overlays).
    public static func shouldFloat(
        role: String,
        subrole: String
    ) -> Bool {
        guard role == kAXWindowRole else { return true }
        return subrole != kAXStandardWindowSubrole
    }

    /// Evaluates role/subrole and WindowServer layer: layer != 0
    /// never tiles at adoption, even when the subrole momentarily
    /// reads AXStandardWindow — apps mid-launch report unreliable
    /// subroles. A recheck never floats a tiled window on the
    /// layer (#2572).
    public static func shouldFloat(
        role: String,
        subrole: String,
        layer: Int
    ) -> Bool {
        layer != 0 || shouldFloat(role: role, subrole: subrole)
    }

    /// Returns CGWindow layer for window ID, or nil if unlisted:
    /// SkyLight's level, else the public list's read, which waits on
    /// this process's pending window updates (#2531).
    public static func windowLayer(of id: WindowID) -> Int? {
        SkyLight.windowLevel(CGWindowID(id.raw))
            ?? serverSnapshot(of: id).layer
    }

    /// Snapshot of window properties from WindowServer
    /// (`kCGWindowBounds`, CG global top-left coordinates) — one
    /// round trip shared by ignore/float/helper classification;
    /// never query the server in a loop.
    public struct WindowServerSnapshot: Sendable {
        public let layer: Int?
        public let alpha: Double?
        public let bounds: CGRect?
    }

    public static func serverSnapshot(
        of id: WindowID
    ) -> WindowServerSnapshot {
        let list = WindowListRead.copy(
            "serverSnapshot",
            [.optionIncludingWindow],
            relativeTo: CGWindowID(id.raw)
        )
        guard let info = list?.first else {
            return WindowServerSnapshot(
                layer: nil,
                alpha: nil,
                bounds: nil
            )
        }
        let bounds =
            (info[kCGWindowBounds as String] as? [String: Any])
            .flatMap {
                CGRect(
                    dictionaryRepresentation: $0 as CFDictionary
                )
            }
        return WindowServerSnapshot(
            layer: info[kCGWindowLayer as String] as? Int,
            alpha: info[kCGWindowAlpha as String] as? Double,
            bounds: bounds
        )
    }

    /// One on-screen window as the front-to-back read lists it.
    public struct ListedWindow: Equatable, Sendable {
        public let number: CGWindowID
        public let pid: pid_t
        public let layer: Int
        /// CG global bounds, top-left origin — as AX frames are.
        public let frame: CGRect
        /// The owning process's name, as the WindowServer lists it.
        public let owner: String

        public init(
            number: CGWindowID,
            pid: pid_t,
            layer: Int,
            frame: CGRect,
            owner: String = ""
        ) {
            self.number = number
            self.pid = pid
            self.layer = layer
            self.frame = frame
            self.owner = owner
        }
    }

    /// Every on-screen, visible window of any layer, FRONT to back
    /// — the order the WindowServer composites them in (#1787).
    /// The one front-to-back read: a consumer filters layers.
    /// `includingDesktopElements` keeps what macOS counts as the
    /// desktop — a below-normal bar such as SketchyBar's, at layer
    /// −20, as well as the wallpaper and desktop icons.
    public static func frontToBackWindows(
        includingDesktopElements: Bool = false,
        isOwnChrome: (pid_t, Int) -> Bool
    ) -> [ListedWindow] {
        let list =
            WindowListRead.copy(
                "frontToBack",
                listOptions(
                    includingDesktopElements: includingDesktopElements
                )
            ) ?? []
        return listedWindows(in: list, isOwnChrome: isOwnChrome)
    }

    /// The read's options: on-screen windows, the desktop's left out
    /// unless asked for.
    static func listOptions(
        includingDesktopElements: Bool
    ) -> CGWindowListOption {
        includingDesktopElements
            ? [.optionOnScreenOnly]
            : [.optionOnScreenOnly, .excludeDesktopElements]
    }

    /// The visible windows of `list`, KiwiDesk's chrome left out
    /// (`isOwnChrome` of the owner pid and window number): no
    /// overlay is ever a presentation, and an animating ring's
    /// panel spans its screen (#1937). A tiled own window stays.
    static func listedWindows(
        in list: [[String: Any]],
        isOwnChrome: (pid_t, Int) -> Bool
    ) -> [ListedWindow] {
        list.compactMap { info in
            let pid = info[kCGWindowOwnerPID as String] as? pid_t ?? 0
            let number = info[kCGWindowNumber as String] as? Int ?? 0
            guard let layer = info[kCGWindowLayer as String] as? Int,
                (info[kCGWindowAlpha as String] as? Double ?? 0) > 0,
                !isOwnChrome(pid, number),
                let raw = CGWindowID(exactly: number),
                let frame =
                    (info[kCGWindowBounds as String]
                    as? [String: Any])
                    .flatMap({
                        CGRect(dictionaryRepresentation: $0 as CFDictionary)
                    })
            else { return nil }
            return ListedWindow(
                number: raw,
                pid: pid,
                layer: layer,
                frame: frame,
                owner: info[kCGWindowOwnerName as String] as? String ?? ""
            )
        }
    }

    /// The layer-0 frames of `list`, as `listedWindows` reads it.
    static func normalFrames(
        in list: [[String: Any]],
        isOwnChrome: (pid_t, Int) -> Bool
    ) -> [CGRect] {
        listedWindows(in: list, isOwnChrome: isOwnChrome)
            .filter { $0.layer == 0 }.map(\.frame)
    }

    /// CGWindowList's own on-screen flag for ONE window (#1345):
    /// the compositor's draw list, which the managed display's
    /// "current Space" reading lags through a switch (#1023). A
    /// closed window lingers in the list for a while
    /// (os-private-apis-desktop-reads.md) and reads false; nil is a window the
    /// server never had. SkyLight's per-window read answers first
    /// where it can (`SkyLight.windowOnScreen`); the public read
    /// waits on this process's pending window updates (#2531).
    public static func isOnScreen(_ id: WindowID) -> Bool? {
        if let drawn = SkyLight.windowOnScreen(CGWindowID(id.raw)) {
            return drawn
        }
        let list = WindowListRead.copy(
            "isOnScreen",
            [.optionIncludingWindow],
            relativeTo: CGWindowID(id.raw)
        )
        guard let info = list?.first else { return nil }
        return info[kCGWindowIsOnscreen as String] as? Bool ?? false
    }

    /// Detects non-user helper windows on raised layers (#309):
    /// fully transparent or entirely off-screen. Normal-layer (0)
    /// windows are never helpers — KiwiDesk itself parks
    /// inactive-space windows off-screen, and those must stay
    /// managed. An overlay caught mid fade-in self-heals on the
    /// next reconcile. A layer-0 window drawn at no visible size
    /// waits until drawn, at most `DrawWait.cap`, and is left out
    /// of the float raise (`drawsVisibly`, #2840, #3828).
    public static func isInvisibleHelper(
        layer: Int?,
        alpha: Double?,
        bounds: CGRect?,
        displays: [CGRect]
    ) -> Bool {
        guard let layer, layer != 0 else { return false }
        if alpha == 0 { return true }
        guard let bounds, !displays.isEmpty else {
            return false
        }
        return !displays.contains { $0.intersects(bounds) }
    }

    /// Whether `bounds` is a size a window can show: a side of
    /// 1 pt or less is not (#2840). The one such test: the float
    /// raise, the empty-switch yield (#2850) and adoption's draw
    /// wait (`EventLoop.awaitsDraw`, `DrawWait`, #3828) ask it; no
    /// answer keeps the window.
    static func drawsVisibly(bounds: CGRect?) -> Bool {
        guard let bounds else { return true }
        return bounds.width > 1 && bounds.height > 1
    }

    /// CG global bounds of all active displays.
    public static func activeDisplayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard
            CGGetActiveDisplayList(0, nil, &count) == .success,
            count > 0
        else { return [] }
        var ids = [CGDirectDisplayID](
            repeating: 0,
            count: Int(count)
        )
        guard
            CGGetActiveDisplayList(count, &ids, &count) == .success
        else { return [] }
        return ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    }

    /// Whether a window with a raised `level` is not on the public
    /// list yet: being ordered in, its alpha and bounds unread, so
    /// no verdict is taken on it (#3443).
    static func isOrderingIn(
        level: Int?,
        listed: WindowServerSnapshot
    ) -> Bool {
        listed.layer == nil && (level ?? 0) != 0
    }

    /// Detects unbacked auxiliary proxy windows: AX can expose a
    /// transient proxy with no WindowServer window behind it, and
    /// managing it draws a fallback border around system UI. Real
    /// dialogs have a layer; standard windows may be absent
    /// because they live on another native Space.
    public static func isUnbackedAuxiliary(
        role: String,
        subrole: String,
        layer: Int?
    ) -> Bool {
        layer == nil && shouldFloat(role: role, subrole: subrole)
    }

    /// Why a window floats by detection, or nil where it tiles
    /// (#1810) — the one body every producer hands its facts to
    /// (#1933, #1883). Structure is asked before the rules, so a
    /// dialog a rule also matches reports `.panel` — deleting the
    /// rule would not tile it. A standard window the layer alone
    /// floats reports `.raisedLayer` (#2572).
    public static func autoFloatReason(
        _ facts: WindowFacts,
        app: String?,
        rules: FloatRules
    ) -> AutoFloatReason? {
        let structural: AutoFloatReason? =
            if shouldFloat(role: facts.role, subrole: facts.subrole) {
                .panel
            } else if shouldFloat(
                role: facts.role,
                subrole: facts.subrole,
                layer: facts.layer ?? 0
            ) {
                .raisedLayer
            } else {
                nil
            }
        return autoFloatReason(
            structural: structural,
            // Asked only where structure tiles: a standard window
            // on the normal layer, the one shape a disabled zoom
            // button, or Cancel offered in place of close (#2653),
            // marks as fixed-size — and only where a guess may
            // float the app (#2173).
            fixedSize: {
                rules.guess.applies(toApp: app)
                    && (facts.zoomable() == false
                        || facts.cancelsInsteadOfClosing())
            },
            ruleMatches: {
                rules.matches(app: app, title: facts.title())
            }
        )
    }

    /// The reason's order, pure: structure, then a fixed size
    /// (#2070) — a guess `fixedSize` answers only where it applies
    /// (#2173) — and the rule last. The LABEL names the first
    /// obstacle met, so a fixed-size window a rule also matches
    /// reads `.fixedSize` and, once tiled by a Tile rule, `.rule`.
    /// Each is asked only where the one before tiles: the later
    /// ones cost a read.
    public static func autoFloatReason(
        structural: AutoFloatReason?,
        fixedSize: () -> Bool,
        ruleMatches: () -> Bool
    ) -> AutoFloatReason? {
        if let structural { return structural }
        if fixedSize() { return .fixedSize }
        return ruleMatches() ? .rule : nil
    }
}

extension AXHelper {
    /// Detects macOS native tab group (`AXTabGroup`); also read
    /// off the main actor by the list read.
    public static func hasNativeTabs(
        _ element: AXUIElement
    ) -> Bool {
        guard
            let children = attribute(
                element,
                kAXChildrenAttribute,
                as: [AXUIElement].self
            )
        else { return false }
        return children.contains {
            role(of: $0) == "AXTabGroup"
        }
    }
}
