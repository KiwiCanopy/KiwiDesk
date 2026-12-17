import Combine
import CoreGraphics
import KiwiDeskCore

/// The look picker's smooth backdrops (#3965): the selected look's and
/// its two neighbours', so a step finds its picture ready. None is
/// begun while the steps still come, for the row's motion needs the
/// main actor. Until one is ready, or where none can be drawn, the
/// backdrop draws live. Only the backdrop observes it, so a finished
/// picture redraws no card.
@MainActor
final class LookPickerGrounds: ObservableObject {
    typealias Draw =
        @MainActor (LookPickerEntry, TilingSettings) async -> CGImage?

    /// What a backdrop is drawn from: a repaint asks for another.
    private struct Key: Equatable {
        let inks: LookGroundInks
        let pattern: LookPattern?

        init(_ entry: LookPickerEntry, _ settings: TilingSettings) {
            inks = LookGroundInks(entry.painted(over: settings))
            pattern = entry.pattern
        }
    }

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
    @Published private var ready: [(key: Key, image: CGImage)] = []
    /// What is still to draw, in order; a step or a repaint replaces it.
    private var wanted:
        [(key: Key, entry: LookPickerEntry, settings: TilingSettings)] = []
    private var drawing: Key?
    /// The pictures that may stay; one finished past its use is dropped.
    private var kept: [Key] = []
    /// The drawing loop. Only a test may read it from outside, to await
    /// it: nil means idle, never that a picture was drawn.
    private(set) var work: Task<Void, Never>?

    /// A nil `draw` leaves every backdrop live.
    init(
        pause: @escaping @MainActor () async -> Void = {
            try? await Task.sleep(for: .milliseconds(500))
        },
        draw: Draw?
    ) {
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
        let near = entries.map { (key($0, settings), $0, settings) }
        kept = near.map(\.0) + (leaving.map { [key($0, settings)] } ?? [])
        if ready.contains(where: { !kept.contains($0.key) }) {
            ready.removeAll { !kept.contains($0.key) }
        }
        wanted = near.filter { $0.0 != drawing }
        guard work == nil, !wanted.isEmpty else { return }
        work = Task { [weak self] in
            var settled = 0
            while true {
                while let now = self?.asked, now != settled {
                    settled = now
                    await self?.pause()
                }
                guard let next = self?.next() else { return }
                let image = await draw(next.entry, next.settings)
                self?.finish(next.key, image)
            }
        }
    }

    /// Draws nothing more and publishes nothing for a drawing still in
    /// flight; what is ready stays on screen.
    func stop() {
        wanted = []
        kept = []
    }

    private func next()
        -> (key: Key, entry: LookPickerEntry, settings: TilingSettings)?
    {
        // Two cards may share one paint, drawn by now.
        wanted.removeAll { next in ready.contains { $0.key == next.key } }
        guard !wanted.isEmpty else {
            work = nil
            return nil
        }
        let next = wanted.removeFirst()
        drawing = next.key
        return next
    }

    private func finish(_ key: Key, _ image: CGImage?) {
        drawing = nil
        guard let image, kept.contains(key) else { return }
        ready.append((key, image))
    }
}
