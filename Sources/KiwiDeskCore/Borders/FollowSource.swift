import CoreGraphics

/// Who reported a followed frame — shared by the ring's and the
/// sticky mark's `follow`. The follow guards differ by source
/// (#594): mid-animation the commanded per-tick frame leads
/// every echo on slow-AX apps, so it drives the ring and mark;
/// the echo paths stand down.
///
/// This type owns every "which frame does an overlay render"
/// decision — `applies` for a *reported* frame, `syncFrame` for
/// the steady-state rebuild — so the ring and the mark cannot
/// answer either question differently.
public enum FollowSource {
    /// A per-tick commanded frame from `AnimationEngine.apply`.
    case animationTick
    /// An AX `.windowMoved` / `.windowResized` echo.
    case axEcho

    /// The one follow decision both managers share: which frame
    /// does a reported one render, given what currently owns
    /// the window's frame? Nil = stand down. The tick is the
    /// leading truth mid-flight and always renders — but where
    /// a `pin` says the commanded size re-asks a refused ask
    /// (#677), the truthful render is the commanded ORIGIN at
    /// the pinned size: the app performs our position sets and
    /// refuses the pinned axes, so riding the raw tick would
    /// sweep the overlay out to a size the window never reaches
    /// and snap it back after settle. An echo stands down while
    /// the WindowServer stream tracks the window (#285 — a
    /// coalesced late echo would rewind the overlay behind the
    /// live bounds) and while our own animation drives it
    /// (#594 — the echo trails the commanded frame on slow-AX
    /// apps); when it renders, it renders as reported — the
    /// echo IS reality, so the pin never touches it.
    /// Hoisted here so the ring and the mark cannot drift: a
    /// new decision INPUT changes this signature, and the
    /// compiler then drags both managers through the change
    /// (that is the mechanism — a guard bolted on beside the
    /// call in one `follow` body is still possible, so review
    /// for it). Each manager passes its own predicates
    /// (each asks `WindowServerWatch.hears` under its own
    /// consumer); only the decision is shared.
    ///
    /// `observed` is the window's own reported size while the
    /// tick's ask is one KiwiDesk made itself, nil while it leads
    /// (#3809, `followed`); the pin outranks it per axis.
    ///
    /// `standIn` is the cell plate's frame while one stands in for
    /// the window (#3814): a parked window's frames never move an
    /// overlay that rides its plate, so every source stands down.
    public func renderFrame(
        reported: CGRect,
        pin: SizePin?,
        observed: CGSize?,
        standIn: CGRect?,
        wsTracked: Bool,
        animating: Bool
    ) -> CGRect? {
        guard standIn == nil else { return nil }
        switch self {
        case .animationTick:
            let drawn = Self.followed(reported, observed: observed)
            guard let pin, !pin.isEmpty else { return drawn }
            return CGRect(
                origin: reported.origin,
                size: CGSize(
                    width: pin.width ?? drawn.width,
                    height: pin.height ?? drawn.height
                )
            )
        case .axEcho:
            guard !wsTracked, !animating else { return nil }
            return reported
        }
    }

    /// The frame a steady-state `sync` should render an overlay
    /// at (#596). `spec` is the desired frame the rebuild
    /// computed — `state.windows[id]?.frame`, which is written
    /// only by AX move/resize echoes — and `held` is where the
    /// overlay currently sits, `nil` for one being created now.
    ///
    /// While our own animation drives the window the commanded
    /// per-tick frame is the leading truth, and `spec` is the
    /// echo-fed frame the motion has already left behind. So a
    /// `sync` landing mid-flight (a focus change, a retile burst)
    /// snapped the overlay back to where the window sat before
    /// the motion started, until the next tick (≤16 ms) dragged
    /// it forward — ~31 pt on device. The overlay holds instead,
    /// and takes `spec` the moment the motion stops, which is
    /// also the pass that heals a window whose app never moved.
    ///
    /// A WHOLE-CHOICE hoist, not just the predicate, and
    /// deliberately so: a `sync` is not a *reported* frame, so it
    /// cannot ride `applies` (different question, different
    /// return type), and an enum case would have bought nothing —
    /// exhaustiveness fires inside this type, never at a call
    /// site, so wiring one manager and forgetting the other still
    /// compiles. One body called from both is the only shape that
    /// actually holds them together.
    ///
    /// **Takes no `wsTracked`, and that is a real residual.**
    /// With a live WindowServer stream and no animation of ours —
    /// a user drag — `spec` still lags the live WS bounds, so a
    /// `sync` there snaps the overlay back exactly as above. It is
    /// left alone rather than guarded: standing down on
    /// `wsTracked` would mean `sync` never moves overlay geometry
    /// while the private stream is up, leaning the whole steady
    /// state on it and against the public-fallback doctrine. The
    /// drag path already re-reads WS bounds continuously
    /// (`reconcile`), so it self-corrects within an event.
    ///
    /// `commanded` is the instant path's twin of the tick's
    /// leading truth (#881): the engine's just-issued
    /// `applyInstant` target while its echo is pending, nil
    /// otherwise. `spec` is echo-fed, so a sync landing between
    /// an instant set and its echo drew the overlay a whole
    /// switch behind — monocle park's focus flip, where the
    /// ring sat at the corner the window had already left
    /// (owner QA 2026-08-18). The stamp is cleared by the first
    /// self-echo, so a clamping app's real frame wins the
    /// moment reality reports, and the echo channel itself is
    /// untouched — this leads only while nothing has reported.
    ///
    /// `observed` clamps that lead as it clamps the tick
    /// (`followed`, #3809). `standIn` outranks every input: an
    /// overlay rides a cell plate standing in for its window
    /// (#3814), whatever the parked window does.
    public static func syncFrame(
        spec: CGRect,
        held: CGRect?,
        animating: Bool,
        commanded: CGRect?,
        observed: CGSize?,
        standIn: CGRect?
    ) -> CGRect {
        if let standIn { return standIn }
        guard !animating else { return held ?? spec }
        return commanded.map { followed($0, observed: observed) }
            ?? spec
    }

    /// The frame a WindowServer bounds read renders: the cell
    /// plate's while one stands in for the window (#3814), else
    /// the bounds. Every overlay's bounds read takes it unchanged.
    public static func boundsFrame(
        _ bounds: CGRect,
        standIn: CGRect?
    ) -> CGRect {
        standIn ?? bounds
    }

    /// The one clamp both arms share (#3809): on an ask KiwiDesk
    /// made itself, each axis draws `min(commanded, observed)` at
    /// the commanded origin, so a growing axis follows the window
    /// and a refused grow never moves the overlay, while a
    /// shrinking axis still leads. `observed` nil leads as asked.
    public static func followed(
        _ commanded: CGRect,
        observed: CGSize?
    ) -> CGRect {
        guard let observed else { return commanded }
        return CGRect(
            origin: commanded.origin,
            size: CGSize(
                width: min(commanded.width, observed.width),
                height: min(commanded.height, observed.height)
            )
        )
    }
}
