import Foundation

/// The suggested arrangement of a profile on a screen count it does
/// not know (#3644 ▸ data-model ruling 1): a Space keeps the screen
/// it was on where that screen is connected, a missing screen's
/// Spaces land on Screen 1, and an extra screen takes nothing, so
/// the #1175 heal gives it one Space. Order on a screen is the
/// profile's declared order (ruling 2), so nothing is stored for it.
extension ScreenOrder {
    /// The pins `pins` suggest at this order's count, whole screens
    /// only — the count has no split of its own yet. The source is
    /// the stored set sharing the most connected screens, ties to
    /// the nearer count, then the first stored; with no set sharing
    /// one, a number stays where this order holds it and the rest
    /// land on Screen 1. Without any set, the nearest count of
    /// `counts` (the lower on a tie) is read the same way. A Space
    /// with no pin at the source count stays unpinned.
    public func suggesting(
        _ pins: ScreenPins,
        sets: [MonitorSet],
        counts: Set<Int>
    ) -> [SpaceID: ScreenSlotKey] {
        guard
            let source = suggestionSource(sets: sets, counts: counts),
            let first = key(number: 1)
        else { return [:] }
        var carried = carriedNumbers(from: source.monitors)
        if carried.isEmpty {
            for number in 1...count { carried[number] = number }
        }
        return pins.view(count: source.count).mapValues { slot in
            carried[slot.number].flatMap { key(number: $0) } ?? first
        }
    }

    /// The screen each Space of `pins` comes from, read from the
    /// source `suggesting` reads (#3644 ▸ previews ruling 1): the
    /// number its screen holds here where that screen is connected,
    /// else its number at the source count, a screen gone. The New
    /// Screen Setup window names a Space shown off that number.
    public func homes(
        _ pins: ScreenPins,
        sets: [MonitorSet],
        counts: Set<Int>
    ) -> [SpaceID: Int] {
        guard let source = suggestionSource(sets: sets, counts: counts)
        else { return [:] }
        let carried = carriedNumbers(from: source.monitors)
        return pins.view(count: source.count).mapValues { slot in
            carried.isEmpty
                ? slot.number : carried[slot.number] ?? slot.number
        }
    }

    /// The source a suggestion reads: a stored set, or a bare count
    /// with no screens to match.
    private func suggestionSource(
        sets: [MonitorSet],
        counts: Set<Int>
    ) -> (count: Int, monitors: [String])? {
        var best: (shared: Int, distance: Int, set: MonitorSet)?
        for set in sets where set.monitors.count != count {
            let shared = carriedNumbers(from: set.monitors).count
            let distance = abs(set.monitors.count - count)
            if let held = best,
                shared < held.shared
                    || (shared == held.shared && distance >= held.distance)
            {
                continue
            }
            best = (shared, distance, set)
        }
        if let set = best?.set {
            return (set.monitors.count, set.monitors)
        }
        let nearest = counts.filter { $0 > 0 && $0 != count }.min {
            (abs($0 - count), $0) < (abs($1 - count), $1)
        }
        return nearest.map { ($0, []) }
    }

    /// Each number of `monitors` whose screen this order holds, with
    /// the number it holds here; each connected screen taken once,
    /// so twins carry in stored order.
    private func carriedNumbers(from monitors: [String]) -> [Int: Int] {
        var left = Array(fingerprints.enumerated())
        var carried: [Int: Int] = [:]
        for (index, fingerprint) in monitors.enumerated() {
            guard
                let at = left.firstIndex(where: { $0.element == fingerprint })
            else { continue }
            carried[index + 1] = left.remove(at: at).offset + 1
        }
        return carried
    }

    /// Fewer screens than every stored set of other counts (#3644):
    /// the set sharing the most connected screens, ties to the
    /// smaller set, then the first stored, keeps its survivors in
    /// its own order as Screen 1…k, and the other screens follow,
    /// left to right. Nil where no set shares a screen.
    static func shrinking(
        _ sets: [MonitorSet],
        sorted: [Display]
    ) -> ScreenOrder? {
        var best: (shared: Int, size: Int, order: ScreenOrder)?
        for set in sets where set.monitors.count > sorted.count {
            let (known, rest) = knownSlots(set, among: sorted)
            guard !known.isEmpty else { continue }
            if let held = best,
                known.count < held.shared
                    || (known.count == held.shared
                        && set.monitors.count >= held.size)
            {
                continue
            }
            let survivors = known.sorted().map { set.monitors[$0] }
            best = (
                known.count, set.monitors.count,
                ScreenOrder(survivors + rest.map(\.fingerprint))
            )
        }
        return best?.order
    }
}
