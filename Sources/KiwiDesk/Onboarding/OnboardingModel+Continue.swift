/// What each page's button does with the tour's plan.
extension OnboardingModel {
    func continueAfterAccessibility() {
        advance()
    }

    /// The tour stays on the grant page, which narrates the
    /// arrangement it starts; Continue then moves on.
    func startTiling() {
        guard isTrusted, !hasStartedTiling else { return }
        onStartTiling()
    }

    /// The looks step is always next (#1720).
    func continueAfterSpaces() {
        advance()
    }

    func continueAfterLooks() {
        advance()
    }

    func continueAfterBars() {
        advance()
    }

    func continueAfterSwitcher() {
        advance()
    }

    func continueAfterKeys() {
        advance()
    }

    func continueAfterGestures() {
        advance()
    }
}
