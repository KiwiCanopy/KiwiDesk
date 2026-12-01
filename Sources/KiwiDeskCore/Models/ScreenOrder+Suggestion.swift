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
        let carried = carried(from: source)
        return pins.view(count: source.count).mapValues { slot in
            carried[slot.number].flatMap { key(number: $0) } ?? first
        }
    }

    /// Where a Space of a suggestion comes from (#3644 ▸ previews
    /// item 1): a connected screen, by the number it holds here, or
    /// a screen gone, by its number at the source count. The two
    /// numberings can share an integer, so they never share a case.
    public enum Home: Hashable, Sendable {
        case screen(Int)
        case gone(Int)
    }

    /// Each Space of `pins`'s home, read from the source
    /// `suggesting` reads; with no source screen connected, a number
    /// this order holds stays a screen and the rest are gone.
    public func homes(
        _ pins: ScreenPins,
        sets: [MonitorSet],
        counts: Set<Int>
    ) -> [SpaceID: Home] {
        guard let source = suggestionSource(sets: sets, counts: counts)
        else { return [:] }
        let carried = carried(from: source)
        return pins.view(count: source.count).mapValues { slot in
            carried[slot.number].map(Home.screen) ?? .gone(slot.number)
        }
    }

    /// What the suggestion changes against its source (#3644 ▸
    /// previews copy deck): the source's numbers whose screens are
    /// gone, and this order's numbers no source screen held. A count
    /// change can do both, when a screen is also swapped.
    public struct Change: Equatable, Sendable {
        public let gone: [Int]
        public let added: [Int]

        public init(gone: [Int] = [], added: [Int] = []) {
            self.gone = gone
            self.added = added
        }
    }

    /// The change `suggesting` makes for `sets` and `counts`; nil
    /// with no source, or where nothing is gone or added.
    public func change(
        sets: [MonitorSet],
        counts: Set<Int>
    ) -> Change? {
        guard let source = suggestionSource(sets: sets, counts: counts)
        else { return nil }
        let carried = carried(from: source)
        let held = Set(carried.values)
        let change = Change(
            gone: (1..<source.count + 1).filter { carried[$0] == nil },
            added: (1..<count + 1).filter { !held.contains($0) }
        )
        return change.gone.isEmpty && change.added.isEmpty ? nil : change
    }

    /// The source's numbers carried onto this order, or, with no
    /// source screen connected, each number both hold kept as it is
    /// — the one fallback the suggestion, its homes and its change
    /// read.
    private func carried(
        from source: (count: Int, monitors: [String])
    ) -> [Int: Int] {
        let carried = carriedNumbers(from: source.monitors)
        guard carried.isEmpty else { return carried }
        // Half-open: an empty order (no screen reported) holds none.
        let both = 1..<min(count, source.count) + 1
        return Dictionary(uniqueKeysWithValues: both.map { ($0, $0) })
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
