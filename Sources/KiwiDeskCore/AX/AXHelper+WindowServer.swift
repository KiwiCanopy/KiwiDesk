import AppKit
import ApplicationServices

/// WindowServer window query helpers (#662).
extension AXHelper {
    /// Counts layer-0 document windows for process.
    public static func normalWindowCount(
        pid: pid_t,
        onScreenOnly: Bool
    ) -> Int {
        let options: CGWindowListOption =
            onScreenOnly
            ? [.optionOnScreenOnly, .excludeDesktopElements]
            : [.optionAll, .excludeDesktopElements]
        return normalWindowOwners(options: options)
            .count { $0 == pid }
    }

    /// Whether activating `pid` switches no Desktop: it has a window
    /// on screen, or none at all (#446). The second query is paid only
    /// where something could switch.
    public static func activationStaysHere(pid: pid_t) -> Bool {
        normalWindowCount(pid: pid, onScreenOnly: false) == 0
            || normalWindowCount(pid: pid, onScreenOnly: true) > 0
    }

    /// Set of visible layer-0 document window IDs per PID (#675).
    public static func onScreenNormalWindowIDs()
        -> [pid_t: Set<WindowID>]
    {
        var ids: [pid_t: Set<WindowID>] = [:]
        for row in normalWindowRows(
            options: [.optionOnScreenOnly, .excludeDesktopElements]
        ) {
            ids[row.pid, default: []].insert(row.id)
        }
        return ids
    }

    /// Every layer-0 document window on ANY Desktop with its
    /// owning pid (#1146) — the id → owner map a per-Desktop
    /// census intersects its space lists with. Not a presence
    /// read: a closed window lingers here for a while (device,
    /// 2026-09-02), so "exists" is the space list's answer.
    public static func allNormalWindowOwners() -> [WindowID: pid_t] {
        Dictionary(
            normalWindowRows(
                options: [.optionAll, .excludeDesktopElements]
            ).map { ($0.id, $0.pid) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    /// On-screen layer-0 document windows with their owners,
    /// front to back (#1785).
    public static func onScreenNormalWindowsFrontToBack()
        -> [(id: WindowID, pid: pid_t)]
    {
        normalWindowRows(
            options: [.optionOnScreenOnly, .excludeDesktopElements]
        )
    }

    /// PIDs owning at least one layer-0 document window (#662, #672).
    public static func pidsWithNormalWindows() -> Set<pid_t> {
        Set(
            normalWindowOwners(
                options: [.optionAll, .excludeDesktopElements]
            )
        )
    }

    /// Front-to-back stacking order across ALL visible window
    /// layers deliberately — overlays and panels interleave with
    /// layer-0 windows, and a layer-filtered read reordered them
    /// (`FloatDetection.shouldFloat`, #418, #684). Returns ids,
    /// never counts: the caller's census keys on identity.
    public static func onScreenStackingOrder() -> [WindowID] {
        guard
            let list = WindowListRead.copy(
                "onScreenStackingOrder",
                [.optionOnScreenOnly, .excludeDesktopElements]
            )
        else { return [] }
        return list.compactMap { info in
            guard
                let raw =
                    (info[kCGWindowNumber as String] as? NSNumber)?
                    .uint32Value
            else { return nil }
            return WindowID(raw)
        }
    }

    private static func normalWindowOwners(
        options: CGWindowListOption
    ) -> [pid_t] {
        normalWindowRows(options: options).map(\.pid)
    }

    /// The one parse of a WindowServer list into its layer-0
    /// document windows — id and owner — every counting read
    /// above derives from.
    private static func normalWindowRows(
        options: CGWindowListOption
    ) -> [(id: WindowID, pid: pid_t)] {
        guard
            let list = WindowListRead.copy(
                "normalWindowRows",
                options
            )
        else { return [] }
        return list.compactMap { info in
            guard
                let pid =
                    (info[kCGWindowOwnerPID as String]
                    as? NSNumber)?.int32Value,
                let layer =
                    (info[kCGWindowLayer as String]
                    as? NSNumber)?.intValue,
                layer == 0,
                let raw =
                    (info[kCGWindowNumber as String]
                    as? NSNumber)?.uint32Value
            else { return nil }
            return (WindowID(raw), pid)
        }
    }
}
