import CoreGraphics

/// What a scroll-gesture consumer hears (#1656, #1519).
public struct ScrollGestureEvent: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// `.lifted` is the fingers leaving the pad, ahead of any
        /// momentum: trackpad only, and only after a `.began`. An
        /// `.ended` with none before it is an interruption (#4515).
        case began, changed, lifted, ended
    }

    /// A trackpad gesture carries phases and momentum; a wheel
    /// burst is a run of phaseless events ended by a pause.
    public enum Input: Equatable, Sendable {
        case trackpad, wheel
    }

    public var chord: ScrollChord
    public var kind: Kind
    public var input: Input
    /// Points; zero on every kind but `.changed`. The direction is
    /// final: `ScrollGestureSettings.isNatural` is applied before a
    /// consumer hears it.
    public var delta: CGVector
    /// True for the momentum that follows a trackpad lift.
    public var momentum: Bool
    public var location: CGPoint
    /// When the tap read it, in `CFAbsoluteTime` seconds: the
    /// hand's own spacing, which a busy main actor would squash.
    /// No default: an event built without it reads as a spin.
    public var time: Double
    /// A wheel burst's axis, which the router names from its first
    /// notch and owns the burst by; the runner picks the burst's
    /// binding from it, never from a reading of its own.
    public var sideways = false
    /// True where Natural scrolling off reversed `delta`; set by
    /// `ScrollGestures.receive` alone.
    public var reversed = false

    /// The hand's own motion, whatever Natural scrolling says: a
    /// direction table's arm means the fingers' way (#3199 ▸ it
    /// never flips a per-direction arm).
    public var hand: CGVector {
        reversed ? CGVector(dx: -delta.dx, dy: -delta.dy) : delta
    }
}

/// The chords the tap consumes, per input (#3199): a chord owns
/// only the scrolls a binding answers, so an input left unbound
/// under a bound chord still reaches the window. An array literal
/// names chords bound on every input.
public struct ScrollTapChords: Equatable, Sendable,
    ExpressibleByArrayLiteral
{
    /// Phased scrolls: a trackpad or Magic Mouse swipe.
    public var swipe: Set<ScrollChord>
    /// A wheel burst whose first notch runs vertically.
    public var wheel: Set<ScrollChord>
    /// A wheel burst whose first notch runs sideways.
    public var wheelX: Set<ScrollChord>

    public init(
        swipe: Set<ScrollChord> = [],
        wheel: Set<ScrollChord> = [],
        wheelX: Set<ScrollChord> = []
    ) {
        self.swipe = swipe
        self.wheel = wheel
        self.wheelX = wheelX
    }

    public init(arrayLiteral chords: ScrollChord...) {
        let all = Set(chords)
        self.init(swipe: all, wheel: all, wheelX: all)
    }

    var isEmpty: Bool { swipe.isEmpty && wheel.isEmpty && wheelX.isEmpty }

    /// The chords a gesture of `input` on that axis is owned on.
    func owners(
        _ input: ScrollGestureEvent.Input,
        sideways: Bool
    ) -> Set<ScrollChord> {
        input == .trackpad ? swipe : sideways ? wheelX : wheel
    }
}

/// Decides, per scroll event, whether a registered chord owns it
/// — and so the tap CONSUMES it — and what its consumer hears.
///
/// A gesture's owner is fixed when it STARTS: a scroll that began
/// without the chord is never taken mid-flight, and a trackpad
/// gesture that began with it keeps its momentum after the keys
/// are let go. A wheel burst ends at a pause or as soon as the
/// chord stops matching, since a wheel has no lift to wait for.
/// Pure and clock-driven: the tap calls `expire(now:)` at
/// `deadline`. Runs on the tap thread alone.
struct ScrollGestureRouter {
    /// A lift is followed by momentum within a frame or two; with
    /// none by then the gesture has ended.
    static let momentumGrace = 0.1
    /// A wheel's notches of one burst arrive well inside this;
    /// held above `ScrollStepMeter.wheelQuiet`, the notch quiet
    /// the burst's end clears.
    static let wheelPause = 0.25

    private struct Owner {
        var chord: ScrollChord
        var input: ScrollGestureEvent.Input
        /// A wheel burst's axis, named by its first notch.
        var sideways = false
        var began: Bool
        /// Where the gesture last was: an expiry ends it there.
        var location: CGPoint
    }

    var chords: ScrollTapChords = []
    private var owner: Owner?
    /// A touch passed through without moving (`.mayBegin`): the
    /// `.began` that follows stays the app's even if the chord is
    /// pressed since. Lives for that one handoff only.
    private var passing = false
    private(set) var deadline: Double?
    /// The clock of the call in progress, stamped on every event.
    private var clock = 0.0

    /// Routes one sample: `consume` says whether the event is
    /// swallowed, `events` what the owning consumer hears. A
    /// gesture whose chord was unbound mid-flight is released, so
    /// the rest of that scroll reaches the window again.
    mutating func route(
        _ sample: ScrollSample,
        now: Double
    ) -> (consume: Bool, events: [ScrollGestureEvent]) {
        clock = now
        var released: [ScrollGestureEvent] = []
        if let owner,
            !chords.owners(owner.input, sideways: owner.sideways)
                .contains(owner.chord)
        {
            released = end(at: sample.location)
        }
        let routed = routeSample(sample, now: now)
        return (routed.consume, released + routed.events)
    }

    private mutating func routeSample(
        _ sample: ScrollSample,
        now: Double
    ) -> (consume: Bool, events: [ScrollGestureEvent]) {
        defer { owner?.location = sample.location }
        if sample.momentum != .none {
            return routeMomentum(sample, now: now)
        }
        switch sample.phase {
        case .mayBegin, .began:
            if sample.phase == .began, passing, owner == nil {
                passing = false
                return (false, [])
            }
            passing = false
            var events = end(at: sample.location)
            guard
                owns(
                    sample.chord,
                    in: chords.owners(.trackpad, sideways: false)
                )
            else {
                passing = sample.phase == .mayBegin
                return (false, events)
            }
            owner = Owner(
                chord: sample.chord,
                input: .trackpad,
                began: false,
                location: sample.location
            )
            deadline = nil
            if sample.phase == .began {
                events += begin(sample)
                if sample.delta != .zero {
                    events.append(event(.changed, sample))
                }
            }
            return (true, events)
        case .changed:
            guard owner?.input == .trackpad else { return (false, []) }
            let events = begin(sample) + [event(.changed, sample)]
            return (true, events)
        case .ended:
            guard owner?.input == .trackpad else {
                passing = false
                return (false, [])
            }
            deadline = now + Self.momentumGrace
            guard owner?.began == true else { return (true, []) }
            var lift = event(.lifted, sample)
            lift.delta = .zero
            return (true, [lift])
        case .cancelled:
            guard owner?.input == .trackpad else {
                passing = false
                return (false, [])
            }
            return (true, end(at: sample.location))
        case .none:
            return routeWheel(sample, now: now)
        }
    }

    /// A bound chord that is not empty: a plain scroll is never
    /// owned, whatever chord set the tap was handed.
    private func owns(
        _ chord: ScrollChord,
        in bound: Set<ScrollChord>
    ) -> Bool {
        !chord.isEmpty && bound.contains(chord)
    }

    /// Ends an owned gesture whose deadline has passed, where it
    /// last was.
    mutating func expire(now: Double) -> [ScrollGestureEvent] {
        guard let deadline, now >= deadline, let owner else {
            return []
        }
        clock = now
        return end(at: owner.location)
    }

    /// Ends an owned gesture at once: the tap missed events, so the
    /// lift may be among them (#4515).
    mutating func interrupt(now: Double) -> [ScrollGestureEvent] {
        guard let owner else { return [] }
        clock = now
        return end(at: owner.location)
    }

    private mutating func routeMomentum(
        _ sample: ScrollSample,
        now: Double
    ) -> (consume: Bool, events: [ScrollGestureEvent]) {
        guard owner?.input == .trackpad else { return (false, []) }
        deadline = nil
        if sample.momentum == .ended {
            return (true, end(at: sample.location))
        }
        return (true, [event(.changed, sample, momentum: true)])
    }

    private mutating func routeWheel(
        _ sample: ScrollSample,
        now: Double
    ) -> (consume: Bool, events: [ScrollGestureEvent]) {
        var events: [ScrollGestureEvent] = []
        if let owner, owner.input != .wheel || owner.chord != sample.chord {
            events = end(at: sample.location)
        }
        if owner == nil {
            // A burst's first notch names its axis, as the runner
            // reads it (`ScrollRoute.action(for:)`).
            let sideways = abs(sample.delta.dx) > abs(sample.delta.dy)
            guard
                owns(
                    sample.chord,
                    in: chords.owners(.wheel, sideways: sideways)
                )
            else {
                return (false, events)
            }
            owner = Owner(
                chord: sample.chord,
                input: .wheel,
                sideways: sideways,
                began: false,
                location: sample.location
            )
            events += begin(sample)
        }
        deadline = now + Self.wheelPause
        return (true, events + [event(.changed, sample)])
    }

    private mutating func begin(
        _ sample: ScrollSample
    ) -> [ScrollGestureEvent] {
        guard var current = owner, !current.began else { return [] }
        current.began = true
        owner = current
        var began = event(.began, sample)
        began.delta = .zero
        return [began]
    }

    private mutating func end(
        at location: CGPoint
    ) -> [ScrollGestureEvent] {
        guard let current = owner else { return [] }
        owner = nil
        deadline = nil
        guard current.began else { return [] }
        return [
            ScrollGestureEvent(
                chord: current.chord,
                kind: .ended,
                input: current.input,
                delta: .zero,
                momentum: false,
                location: location,
                time: clock,
                sideways: current.sideways
            )
        ]
    }

    private func event(
        _ kind: ScrollGestureEvent.Kind,
        _ sample: ScrollSample,
        momentum: Bool = false
    ) -> ScrollGestureEvent {
        ScrollGestureEvent(
            chord: owner?.chord ?? sample.chord,
            kind: kind,
            input: owner?.input ?? .wheel,
            delta: sample.delta,
            momentum: momentum,
            location: sample.location,
            time: clock,
            sideways: owner?.sideways ?? false
        )
    }
}
