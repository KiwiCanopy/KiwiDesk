/// `body` as an event-loop seam. The loop's off-main reads are
/// `@Sendable` (#4015), so a fixture's closure over main-actor state
/// goes through this; it traps where the seam runs off the main
/// actor. A fixture that lets a read run there hands the seam a
/// `@Sendable` closure of its own.
func onMain<R>(
    _ body: @escaping @MainActor () -> R
) -> @Sendable () -> R {
    { MainActor.assumeIsolated { Unchecked(value: body()) }.value }
}

func onMain<A, R>(
    _ body: @escaping @MainActor (A) -> R
) -> @Sendable (A) -> R {
    { a in
        let a = Unchecked(value: a)
        return MainActor.assumeIsolated {
            Unchecked(value: body(a.value))
        }.value
    }
}

func onMain<A, B, R>(
    _ body: @escaping @MainActor (A, B) -> R
) -> @Sendable (A, B) -> R {
    { a, b in
        let given = Unchecked(value: (a, b))
        return MainActor.assumeIsolated {
            Unchecked(value: body(given.value.0, given.value.1))
        }.value
    }
}

/// Carries a value across `assumeIsolated`, which stays on one
/// thread.
private struct Unchecked<T>: @unchecked Sendable {
    let value: T
}
