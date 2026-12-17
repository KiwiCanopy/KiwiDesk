import Combine
import CoreGraphics
import KiwiDeskCore

/// The look picker's smooth backdrops (#3965): the selected look's and
/// its two neighbours', so a step finds its picture ready. None is
/// begun while the steps still come, for the row's motion needs the
/// main actor. Measuring alone goes on, since a step may show any card:
/// a small drawing of some 2 ms each. Until a backdrop is ready, or
/// where none can be drawn, it draws live. Only the backdrop and the
/// caption observe it, so a finished picture redraws no card.
@MainActor
final class LookPickerGrounds: ObservableObject {
    typealias Draw =
        @MainActor (LookPickerEntry, TilingSettings, LookCaptionShade?)
        async -> CGImage?
    /// Draws a card's backdrop small, then reads its shade from it,
    /// which any thread may.
    typealias Measure =
        @MainActor (LookPickerEntry, TilingSettings) ->
        @Sendable () -> LookCaptionShade?

    /// What a backdrop is drawn from: a repaint asks for another.
    private struct Key: Equatable {
        let inks: LookGroundInks
        let pattern: LookPattern?
        /// Whether the shade reaches under the button (`LookCaptionSeat`).
        let hasButton: Bool

        init(_ entry: LookPickerEntry, _ settings: TilingSettings) {
            inks = LookGroundInks(entry.painted(over: settings))
            pattern = entry.pattern
            hasButton = entry.ownWallpaper != nil
        }
    }

    private let measure: Measure?
    private let draw: Draw?
    /// The wait for a step's motion to land, taken once more where a
    /// step came meanwhile.
    private let pause: @MainActor () async -> Void
    /// Counts the calls to `prepare`.
    private var asked = 0
    /// Each card's key by its id: painting a look costs about a
    /// millisecond, and every step and redraw asks for several.
    private var keys: [String: Known] = [:]
    private typealias Known =
        (entry: LookPickerEntry, settings: TilingSettings, key: Key)
    /// What the caption needs over each card's backdrop (#3976).
    @Published private var shades: [(key: Key, shade: LookCaptionShade)] = []
    /// Measures the cards behind the first; for a test to await.
    private(set) var measuring: Task<Void, Never>?
    @Published private var ready: [(key: Key, image: CGImage)] = []
    /// What is still to draw, in order; a step or a repaint replaces it.
    private var wanted:
        [(key: Key, entry: LookPickerEntry, settings: TilingSettings)] = []
    /// The pictures that may stay; one finished past its use is dropped.
    private var kept: [Key] = []
    private var stopped = false
    /// The drawing loop. Only a test may read it from outside, to await
    /// it: nil means idle, never that a picture was drawn.
    private(set) var work: Task<Void, Never>?

    /// A nil `draw` leaves every backdrop live.
    init(
        pause: @escaping @MainActor () async -> Void = {
            try? await Task.sleep(for: .milliseconds(500))
        },
        measure: Measure? = nil,
        draw: Draw?
    ) {
        self.measure = measure
        self.pause = pause
        self.draw = draw
    }

    private func key(
        _ entry: LookPickerEntry,
        _ settings: TilingSettings
    ) -> Key {
        if let known = keys[entry.id], known.entry == entry,
            known.settings == settings
        {
            return known.key
        }
        let key = Key(entry, settings)
        keys[entry.id] = (entry, settings, key)
        return key
    }

    /// `entry`'s smooth backdrop, nil until it is ready.
    func image(
        of entry: LookPickerEntry?,
        over settings: TilingSettings
    ) -> CGImage? {
        guard let entry, !ready.isEmpty else { return nil }
        let key = key(entry, settings)
        return ready.first { $0.key == key }?.image
    }

    /// `entry`'s caption shade, nil until it is measured.
    func shade(
        of entry: LookPickerEntry?,
        over settings: TilingSettings
    ) -> LookCaptionShade? {
        guard let entry, !shades.isEmpty else { return nil }
        let key = key(entry, settings)
        return shades.first { $0.key == key }?.shade
    }

    /// Measures every card once, as the picker opens or its settings
    /// change, so a step never does: `cards`' first now, the rest
    /// between the main actor's other work.
    func measure(
        _ cards: [LookPickerEntry],
        over settings: TilingSettings
    ) {
        measuring?.cancel()
        stopped = false
        guard let measure, let first = cards.first else { return }
        if shade(of: first, over: settings) == nil {
            keep(measure(first, settings)(), for: key(first, settings))
        }
        measuring = Task { [weak self] in
            for card in cards.dropFirst() {
                guard !Task.isCancelled else { return }
                await self?.measured(card, settings)
            }
        }
    }

    @discardableResult
    private func measured(
        _ entry: LookPickerEntry,
        _ settings: TilingSettings
    ) async -> LookCaptionShade? {
        if let known = shade(of: entry, over: settings) { return known }
        guard let read = measure?(entry, settings) else { return nil }
        let shade = await Task.detached(priority: .userInitiated) {
            read()
        }.value
        keep(shade, for: key(entry, settings))
        return self.shade(of: entry, over: settings)
    }

    private func keep(_ shade: LookCaptionShade?, for key: Key) {
        guard !stopped, let shade, !shades.contains(where: { $0.key == key })
        else { return }
        shades.append((key, shade))
    }

    /// Draws each of `entries` not ready yet, in order and one at a
    /// time, and lets go of every other picture but `leaving`'s, which
    /// is still on screen under the next one. A drawing in flight
    /// cannot be stopped: it is kept where it is still of use.
    func prepare(
        _ entries: [LookPickerEntry],
        leaving: LookPickerEntry? = nil,
        over settings: TilingSettings
    ) {
        guard let draw else { return }
        asked += 1
        stopped = false
        let near = entries.map { (key($0, settings), $0, settings) }
        kept = near.map(\.0) + (leaving.map { [key($0, settings)] } ?? [])
        if ready.contains(where: { !kept.contains($0.key) }) {
            ready.removeAll { !kept.contains($0.key) }
        }
        wanted = near
        guard work == nil, !wanted.isEmpty else { return }
        work = Task { [weak self] in
            var settled = 0
            while true {
                while let now = self?.asked, now != settled {
                    settled = now
                    await self?.pause()
                }
                guard let next = self?.next() else { return }
                let shade = await self?.measured(next.entry, next.settings)
                guard self?.stopped == false else {
                    self?.work = nil
                    return
                }
                let image = await draw(next.entry, next.settings, shade)
                self?.finish(next.key, image)
            }
        }
    }

    /// Draws nothing more and publishes nothing for a drawing or a
    /// measurement still in flight; what is ready stays on screen.
    func stop() {
        stopped = true
        measuring?.cancel()
        wanted = []
        kept = []
    }

    private func next()
        -> (key: Key, entry: LookPickerEntry, settings: TilingSettings)?
    {
        // Drawn by now: in flight as it was asked for, or another
        // card's of the same paint.
        wanted.removeAll { next in ready.contains { $0.key == next.key } }
        guard !wanted.isEmpty else {
            work = nil
            return nil
        }
        return wanted.removeFirst()
    }

    private func finish(_ key: Key, _ image: CGImage?) {
        guard let image, kept.contains(key) else { return }
        ready.append((key, image))
    }
}
